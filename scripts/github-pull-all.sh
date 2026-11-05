#!/usr/bin/env bash
# Clone or fast-forward every repository owned by a GitHub user.
#
# Discovery uses the GitHub REST API, never `gh`:
#   * GH_TOKEN / GITHUB_TOKEN set      -> all repos (public + private)
#   * otherwise `git credential fill`  -> all repos if git's configured
#                                         credential helper has a GitHub token
#   * otherwise unauthenticated API    -> public repos only
#
# An SSH key cannot enumerate repositories. SSH is only a transport credential;
# GitHub exposes no listing endpoint over it. `ssh -T git@github.com` reveals
# the account, and `git ls-remote git@github.com:<owner>/<repo>.git` tests access
# to a name you already know (failure is identical for "missing" and "denied",
# so it only proves access, never absence). To pull private repos without an API
# token, list their names in the manifest file.
#
# Usage:
#   ./github-pull-all.sh [options] [pattern ...]
#
# Patterns are shell globs matched against "<owner>/<repo>" or "<repo>".
# With no pattern every discovered repo is processed.
#
# Options:
#   -d, --dir DIR        clone root (default: $GITHUB_PULL_DIR or ~/code)
#   -u, --user USER      GitHub owner (default: auto-detected)
#   -l, --list           print repos with visibility, do not clone or update
#       --https          use HTTPS (git credential helper) instead of SSH
#       --ssh-key PATH   force PATH as the SSH identity
#       --no-forks       skip forks
#       --no-archived    skip archived repos
#       --manifest PATH  extra repo names for token-less private access
#                        (default: ${XDG_CONFIG_HOME:-~/.config}/github-pull-all/repos.txt)
#   -h, --help
#
# Environment: GITHUB_PULL_DIR, GITHUB_USER, GH_TOKEN, GITHUB_TOKEN
#
# Exit status: 0 when every selected repo is current, 1 when any failed.
set -euo pipefail

DIR=${GITHUB_PULL_DIR:-$HOME/code}
USER_ARG=${GITHUB_USER:-}
LIST_ONLY=0
TRANSPORT=ssh
SSH_KEY=
INCLUDE_FORKS=1
INCLUDE_ARCHIVED=1
MANIFEST=${XDG_CONFIG_HOME:-$HOME/.config}/github-pull-all/repos.txt
PATTERNS=()

TMP=$(mktemp -d "${TMPDIR:-/tmp}/github-pull-all.XXXXXX")
trap 'rm -rf "$TMP"' EXIT

warn() { printf 'WARN: %s\n' "$*" >&2; }
die() { printf 'ERROR: %s\n' "$*" >&2; exit 1; }

usage() {
  printf 'Clone or fast-forward every repository owned by a GitHub user.\n\n'
  printf 'Usage:\n  %s [options] [pattern ...]\n\n' "${0##*/}"
  cat <<'EOF'
Patterns are shell globs matched against "<owner>/<repo>" or "<repo>".
With no pattern every discovered repo is processed.

Options:
  -d, --dir DIR        clone root (default: $GITHUB_PULL_DIR or ~/code)
  -u, --user USER      GitHub owner (default: auto-detected)
  -l, --list           print repos with visibility, do not clone or update
      --https          use HTTPS (git credential helper) instead of SSH
      --ssh-key PATH   force PATH as the SSH identity
      --no-forks       skip forks
      --no-archived    skip archived repos
      --manifest PATH  extra repo names for token-less private access
  -h, --help

Environment: GITHUB_PULL_DIR, GITHUB_USER, GH_TOKEN, GITHUB_TOKEN
EOF
}

while [ $# -gt 0 ]; do
  case $1 in
    -d | --dir)
      [ $# -ge 2 ] || die "$1 requires a value"
      DIR=$2
      shift 2
      ;;
    -u | --user)
      [ $# -ge 2 ] || die "$1 requires a value"
      USER_ARG=$2
      shift 2
      ;;
    -l | --list) LIST_ONLY=1; shift ;;
    --https) TRANSPORT=https; shift ;;
    --ssh-key)
      [ $# -ge 2 ] || die "$1 requires a value"
      SSH_KEY=$2
      shift 2
      ;;
    --no-forks) INCLUDE_FORKS=0; shift ;;
    --no-archived) INCLUDE_ARCHIVED=0; shift ;;
    --manifest)
      [ $# -ge 2 ] || die "$1 requires a value"
      MANIFEST=$2
      shift 2
      ;;
    -h | --help) usage; exit 0 ;;
    --) shift; while [ $# -gt 0 ]; do PATTERNS+=("$1"); shift; done ;;
    -*) die "unknown option: $1 (try --help)" ;;
    *) PATTERNS+=("$1"); shift ;;
  esac
done

command -v git >/dev/null || die "git not found"
command -v curl >/dev/null || die "curl not found"
command -v jq >/dev/null || die "jq not found"

# ---------------------------------------------------------------- credentials

# Prefer an explicit token; otherwise ask git, which uses whatever credential
# helper is configured. This script never invokes `gh` directly.
get_token() {
  if [ -n "${GH_TOKEN:-}" ]; then
    printf '%s' "$GH_TOKEN"
    return 0
  fi
  if [ -n "${GITHUB_TOKEN:-}" ]; then
    printf '%s' "$GITHUB_TOKEN"
    return 0
  fi
  local out
  out=$(printf 'protocol=https\nhost=github.com\n\n' |
    GIT_TERMINAL_PROMPT=0 git credential fill 2>/dev/null) || true
  printf '%s\n' "$out" | sed -n 's/^password=//p'
}

detect_user() {
  local token=$1 u root url
  if [ -n "$USER_ARG" ]; then
    printf '%s' "$USER_ARG"
    return 0
  fi
  u=$(git config --get github.user 2>/dev/null || true)
  if [ -n "$u" ]; then
    printf '%s' "$u"
    return 0
  fi
  root=$(git -C "$(dirname "$0")" rev-parse --show-toplevel 2>/dev/null || true)
  if [ -n "$root" ]; then
    url=$(git -C "$root" remote get-url origin 2>/dev/null || true)
    u=$(printf '%s\n' "$url" | sed -nE \
      's#^(git@github\.com:|ssh://git@github\.com/|https://github\.com/)([^/]+)/.*#\2#p')
    if [ -n "$u" ]; then
      printf '%s' "$u"
      return 0
    fi
  fi
  u=$(ssh -o BatchMode=yes -o ConnectTimeout=10 -T git@github.com 2>&1 |
    sed -nE 's/^Hi ([^!]+)!.*/\1/p' || true)
  if [ -n "$u" ]; then
    printf '%s' "$u"
    return 0
  fi
  if [ -n "$token" ]; then
    u=$(curl -fsS -H "Authorization: Bearer $token" \
      -H 'Accept: application/vnd.github+json' \
      https://api.github.com/user 2>/dev/null | jq -r '.login // empty' 2>/dev/null || true)
    if [ -n "$u" ]; then
      printf '%s' "$u"
      return 0
    fi
  fi
  return 1
}

TOKEN=$(get_token)
OWNER=$(detect_user "$TOKEN") || die "cannot determine GitHub owner; pass --user USER"

TOKEN_REJECTED=0
if [ -n "$TOKEN" ]; then
  TOKEN_LOGIN=$(curl -fsS -H "Authorization: Bearer $TOKEN" \
    -H 'Accept: application/vnd.github+json' \
    https://api.github.com/user 2>/dev/null | jq -r '.login // empty' 2>/dev/null || true)
  if [ -n "$TOKEN_LOGIN" ] && [ "$TOKEN_LOGIN" != "$OWNER" ]; then
    warn "token authenticates as '$TOKEN_LOGIN', not '$OWNER'; listing public repos plus manifest"
    TOKEN=
    TOKEN_REJECTED=1
  fi
fi
if [ -z "$TOKEN" ] && [ "$TOKEN_REJECTED" -eq 0 ]; then
  warn "no GitHub token (GH_TOKEN/GITHUB_TOKEN/git credential helper): private repos cannot be discovered"
  if [ -f "$MANIFEST" ]; then
    warn "using manifest for extra repos: $MANIFEST"
  else
    warn "list known private repos in $MANIFEST to pull them without a token"
  fi
fi

# ------------------------------------------------------------------ discovery

fetch_api() {
  local token=$1 owner=$2 page=1 body count
  while :; do
    if [ -n "$token" ]; then
      body=$(curl -fsS -H "Authorization: Bearer $token" \
        -H 'Accept: application/vnd.github+json' \
        "https://api.github.com/user/repos?affiliation=owner&per_page=100&page=$page&sort=full_name") || return 1
    else
      body=$(curl -fsS -H 'Accept: application/vnd.github+json' \
        "https://api.github.com/users/$owner/repos?type=owner&per_page=100&page=$page&sort=full_name") || return 1
    fi
    count=$(printf '%s' "$body" | jq 'if type == "array" then length else 0 end')
    case $count in
      '' | *[!0-9]*) return 1 ;;
    esac
    [ "$count" -eq 0 ] && break
    printf '%s' "$body" | jq -r \
      '.[] | [.full_name, (if .private then "private" else "public" end), (if .fork then "fork" else "src" end), (if .archived then "archived" else "active" end)] | @tsv'
    [ "$count" -lt 100 ] && break
    page=$((page + 1))
  done
}

load_manifest() {
  local line full
  [ -f "$MANIFEST" ] || return 0
  while IFS= read -r line || [ -n "$line" ]; do
    line=${line%%#*}
    line=$(printf '%s' "$line" | tr -d '[:space:]')
    [ -n "$line" ] || continue
    case $line in
      */*) full=$line ;;
      *) full="$OWNER/$line" ;;
    esac
    printf '%s\tmanifest\tsrc\tactive\n' "$full"
  done <"$MANIFEST"
}

if [ -n "$TOKEN" ] && ! fetch_api "$TOKEN" "$OWNER" >"$TMP/api.tsv"; then
  warn "authenticated GitHub API request failed; retrying unauthenticated"
  TOKEN=
fi
if [ -z "$TOKEN" ]; then
  fetch_api "" "$OWNER" >"$TMP/api.tsv" || die "GitHub API request failed (network or rate limit)"
fi
load_manifest >"$TMP/manifest.tsv"
cat "$TMP/api.tsv" "$TMP/manifest.tsv" >"$TMP/all.tsv"

matches() {
  local full=$1 name=${1#*/} pat
  for pat in "${PATTERNS[@]}"; do
    # shellcheck disable=SC2254 # glob matching is the point
    case $full in $pat) return 0 ;; esac
    # shellcheck disable=SC2254
    case $name in $pat) return 0 ;; esac
  done
  return 1
}

: >"$TMP/selected.tsv"
: >"$TMP/unique.tsv"
: >"$TMP/seen"
while IFS=$'\t' read -r full vis kind state; do
  [ -n "$full" ] || continue
  if grep -Fxq "$full" "$TMP/seen"; then
    continue
  fi
  printf '%s\n' "$full" >>"$TMP/seen"
  printf '%s\t%s\t%s\t%s\n' "$full" "$vis" "$kind" "$state" >>"$TMP/unique.tsv"
  if [ "$INCLUDE_FORKS" -eq 0 ] && [ "$kind" = fork ]; then
    continue
  fi
  if [ "$INCLUDE_ARCHIVED" -eq 0 ] && [ "$state" = archived ]; then
    continue
  fi
  if [ "${#PATTERNS[@]}" -gt 0 ] && ! matches "$full"; then
    continue
  fi
  printf '%s\t%s\t%s\t%s\n' "$full" "$vis" "$kind" "$state" >>"$TMP/selected.tsv"
done <"$TMP/all.tsv"

total=$(wc -l <"$TMP/unique.tsv" | tr -d ' ')
public=$(awk -F'\t' '$2 == "public"' "$TMP/unique.tsv" | wc -l | tr -d ' ')
private=$(awk -F'\t' '$2 == "private"' "$TMP/unique.tsv" | wc -l | tr -d ' ')
manifest=$(awk -F'\t' '$2 == "manifest"' "$TMP/unique.tsv" | wc -l | tr -d ' ')
forks=$(awk -F'\t' '$3 == "fork"' "$TMP/unique.tsv" | wc -l | tr -d ' ')
archived=$(awk -F'\t' '$4 == "archived"' "$TMP/unique.tsv" | wc -l | tr -d ' ')
selected=$(wc -l <"$TMP/selected.tsv" | tr -d ' ')

printf '%s: %s repos (%s public, %s private' "$OWNER" "$total" "$public" "$private"
if [ "$manifest" -gt 0 ]; then
  printf ', %s manifest' "$manifest"
fi
printf '; %s forks; %s archived) -> %s selected\n' "$forks" "$archived" "$selected"

if [ "$LIST_ONLY" -eq 1 ]; then
  while IFS=$'\t' read -r full vis kind state; do
    printf '%-8s %-6s %-8s %s\n' "$vis" "$kind" "$state" "$full"
  done <"$TMP/selected.tsv"
  exit 0
fi

[ "$selected" -gt 0 ] || { printf 'Nothing matched.\n'; exit 0; }

# --------------------------------------------------------------------- transport

export GIT_TERMINAL_PROMPT=0

if [ "$TRANSPORT" = ssh ]; then
  ssh_args=(-o BatchMode=yes -o ConnectTimeout=10 -o StrictHostKeyChecking=accept-new)
  if [ -n "$SSH_KEY" ]; then
    ssh_args+=(-i "$SSH_KEY" -o IdentitiesOnly=yes)
  fi
  ssh_out=$(ssh "${ssh_args[@]}" -T git@github.com 2>&1 || true)
  ssh_user=$(printf '%s\n' "$ssh_out" | sed -nE 's/^Hi ([^!]+)!.*/\1/p')
  if [ -z "$ssh_user" ]; then
    agent_state=$(ssh-add -l 2>&1 || true)
    key_hint=$HOME/.ssh/id_ed25519
    [ -f "$key_hint" ] || key_hint=$HOME/.ssh/id_rsa
    printf 'ERROR: cannot authenticate to github.com over SSH.\n' >&2
    case $agent_state in
      *"no identities"* | *"Could not open a connection"*)
        printf '  ssh-agent has no identities; a passphrase-protected key must be loaded first:\n' >&2
        ;;
      *) : ;;
    esac
    printf '    ssh-add %s    # Linux\n' "$key_hint" >&2
    printf '    ssh-add --apple-use-keychain %s    # macOS\n' "$key_hint" >&2
    printf '  Or use HTTPS with git'"'"'s credential helper: --https\n' >&2
    exit 1
  fi
  if [ "$ssh_user" != "$OWNER" ]; then
    warn "SSH authenticates as '$ssh_user', target owner is '$OWNER'"
  fi
  ssh_cmd="ssh -o BatchMode=yes -o ConnectTimeout=10 -o StrictHostKeyChecking=accept-new"
  if [ -n "$SSH_KEY" ]; then
    ssh_cmd="$ssh_cmd -i $(printf '%q' "$SSH_KEY") -o IdentitiesOnly=yes"
  fi
  export GIT_SSH_COMMAND=$ssh_cmd
  printf 'SSH: authenticated as %s\n' "$ssh_user"
fi

# ----------------------------------------------------------------------- sync

cloned=0
updated=0
current=0
skipped=0
failed=0

fail() {
  failed=$((failed + 1))
  if [ -n "${2:-}" ]; then
    printf 'fail     %s (%s)\n' "$1" "$2"
  else
    printf 'fail     %s\n' "$1"
  fi
}

# Prefer git's own "error:"/"fatal:" line over trailing noise such as "Aborting".
error_or_last() {
  printf '%s\n' "$1" | awk '
    /^[[:space:]]*(error|fatal):/ { if (msg == "") msg = $0 }
    NF { last = $0 }
    END { print (msg != "" ? msg : (last != "" ? last : "unknown git failure")) }
  '
}

normalize_url() {
  printf '%s\n' "$1" | sed -E \
    's#^git@github\.com:##; s#^ssh://git@github\.com/##; s#^https://github\.com/##; s#\.git$##'
}

sync_repo() {
  local full=$1 name=${1#*/} path url origin norm branch upstream counts behind ahead out
  local status_dirty remote_name remote_branch refspec fetch_url
  path=$DIR/$name
  if [ "$TRANSPORT" = https ]; then
    url="https://github.com/$full.git"
  else
    url="git@github.com:$full.git"
  fi

  if [ -e "$path" ] && [ ! -d "$path/.git" ]; then
    fail "$full" "$path exists and is not a git repository"
    return 0
  fi

  if [ -d "$path/.git" ]; then
    origin=$(git -C "$path" remote get-url origin 2>/dev/null || true)
    norm=$(normalize_url "$origin")
    if [ -n "$origin" ] && [ "$norm" != "$full" ]; then
      fail "$full" "$path has origin $norm"
      return 0
    fi
    if [ -z "$origin" ]; then
      git -C "$path" remote add origin "$url" ||
        { fail "$full" "cannot add origin"; return 0; }
    fi

    branch=$(git -C "$path" symbolic-ref --short -q HEAD 2>/dev/null || true)
    if [ -z "$branch" ]; then
      printf 'skip     %s (detached HEAD)\n' "$full"
      skipped=$((skipped + 1))
      return 0
    fi
    status_dirty=$(git -C "$path" status --porcelain --untracked-files=no 2>/dev/null || true)
    if [ -n "$status_dirty" ]; then
      if git -C "$path" diff --quiet --no-ext-diff --ignore-cr-at-eol 2>/dev/null &&
        git -C "$path" diff --cached --quiet --no-ext-diff --ignore-cr-at-eol 2>/dev/null; then
        printf 'skip     %s (line-ending-only changes)\n' "$full"
      else
        printf 'skip     %s (dirty worktree)\n' "$full"
      fi
      skipped=$((skipped + 1))
      return 0
    fi
    upstream=$(git -C "$path" rev-parse --abbrev-ref --symbolic-full-name '@{u}' 2>/dev/null || true)
    if [ -z "$upstream" ]; then
      printf 'skip     %s (no upstream)\n' "$full"
      skipped=$((skipped + 1))
      return 0
    fi
    remote_name=${upstream%%/*}
    remote_branch=${upstream#*/}
    if [ "$remote_name" = "$upstream" ] || [ -z "$remote_branch" ]; then
      printf 'skip     %s (upstream is not a remote branch)\n' "$full"
      skipped=$((skipped + 1))
      return 0
    fi
    fetch_url=$url
    if [ "$remote_name" != origin ]; then
      fetch_url=$(git -C "$path" remote get-url "$remote_name" 2>/dev/null || true)
      if [ -z "$fetch_url" ]; then
        fail "$full" "upstream remote '$remote_name' has no URL"
        return 0
      fi
    fi
    refspec="refs/heads/$remote_branch:refs/remotes/$remote_name/$remote_branch"
    if ! out=$(git -C "$path" fetch --quiet "$fetch_url" "$refspec" 2>&1); then
      fail "$full" "$(error_or_last "$out")"
      return 0
    fi
    counts=$(git -C "$path" rev-list --left-right --count "$upstream...HEAD" 2>/dev/null || true)
    if [ -z "$counts" ]; then
      fail "$full" "cannot compare with $upstream"
      return 0
    fi
    behind=${counts%%[[:space:]]*}
    ahead=${counts##*[[:space:]]}
    case $behind$behind in
      '' | *[!0-9]*) fail "$full" "cannot parse ahead/behind counts"; return 0 ;;
    esac
    case $ahead$ahead in
      '' | *[!0-9]*) fail "$full" "cannot parse ahead/behind counts"; return 0 ;;
    esac
    if [ "$behind" -eq 0 ]; then
      printf 'current  %s\n' "$full"
      current=$((current + 1))
    elif [ "$ahead" -ne 0 ]; then
      printf 'diverge  %s (%s ahead, %s behind)\n' "$full" "$ahead" "$behind"
      skipped=$((skipped + 1))
    else
      if ! out=$(git -C "$path" merge --ff-only --quiet '@{u}' 2>&1); then
        fail "$full" "$(error_or_last "$out")"
        return 0
      fi
      printf 'update   %s (%s commit%s)\n' "$full" "$behind" "$([ "$behind" -eq 1 ] || printf s)"
      updated=$((updated + 1))
    fi
    return 0
  fi

  if ! out=$(git clone --quiet -- "$url" "$path" 2>&1); then
    fail "$full" "$(error_or_last "$out")"
    return 0
  fi
  printf 'clone    %s\n' "$full"
  cloned=$((cloned + 1))
}

mkdir -p "$DIR" || die "cannot create clone root $DIR"

while IFS=$'\t' read -r full _vis _kind _state; do
  [ -n "$full" ] || continue
  sync_repo "$full"
done <"$TMP/selected.tsv"

printf '\ncloned %s, updated %s, current %s, skipped %s, failed %s\n' \
  "$cloned" "$updated" "$current" "$skipped" "$failed"

[ "$failed" -eq 0 ] || exit 1
