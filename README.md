# nixos-config

> Declarative, reproducible configuration for all my NixOS systems
> Covers workstation/gaming, laptop, and homelab/server use cases.

## Overview

This repository manages **multiple NixOS systems** using a shared modular configuration.
It's designed to be **secure, composable, and automated** using modern Nix tooling.

- **Laptop ("neon")**: Portable KVM/Swiss-Army Knife
- **Homelab Server ("lithium")**: Identity, Backups, Forgejo, Jellyfin
- **Workstation / Gaming ("titanium")**: Dev and Gaming /w Steam/Proton
- Secrets managed via `sops-nix`
- Deployable with `nixos-rebuild` and `darwin-rebuild`

Goofing
```bash
nix --extra-experimental-features repl-flake repl ".#nixosConfigurations.titanium"
nix repl --expr "builtins.getFlake \"$PWD\""
```

```mermaid
---
title: How it all fits together
---
graph TD
    subgraph Entrypoint
        flake
        mkSystem
    end
    subgraph System Configuration
        hosts
        hosts_conf
        hosts_hardware
        hosts_displays
    end
    subgraph User Configuration
        users_default
        users_home
    end
    subgraph Shared Modules
      nixos_mods
      home_mods
    end
    flake["flake.nix"] --> mkSystem["lib/mkSystem"]
    
    mkSystem --> hosts["hosts/{hostname}/default.nix"]
    mkSystem --> users_default["users/{username}/default.nix"]
    users_default --> users_home["users/{username}/home/default.nix"]
    
    hosts --> nixos_mods@{ shape: docs, label: "modules/roles/*"}
    hosts --> hosts_conf["configuration.nix"]
    hosts --> hosts_hardware["hardware.nix"]
    hosts --> hosts_displays["displays.nix (optional)"]
    
    users_home --> home_mods@{ shape: docs, label: "users/{username}/home/*"}

    %% Host hardware facts are merged into every Home Manager user on that host.
    hosts_displays -. "home-manager.sharedModules" .-> home_mods
```

Home Manager configuration is split by who owns the fact:

- **User-level** (`users/<username>/home/*`): keybinds, rules, and preferences
  that follow me to every machine (e.g. `niri.nix`).
- **Host-level** (`hosts/<hostname>/*`): facts about the hardware, such as
  monitor modes and positions in `hosts/titanium/displays.nix`. These are
  injected into every Home Manager user on the host with
  `home-manager.sharedModules`, so the user config never needs to know which
  machine it is on.

## How to use this? (Deployment)

With [home-manager](https://github.com/nix-community/home-manager) included as
an input to the flake, and pulled into the hosts along with their users, this
will automatically apply updates to both the system and user environments.


```bash
# This will show what the flake has to offer.
nix flake show

# Build a VM to test config
nixos-rebuild build-vm --flake .#hostname

# Preview and apply changes on a nixOS system
nixos-rebuild dry-run --flake .#hostname
sudo nixos-rebuild switch --flake .#hostname

# Preview and apply changes on a macOS system
darwin-rebuild dry-run --flake .#hostname
darwin-rebuild switch --flake .#hostname

# Generate an Install ISO
nixos-rebuild build-image --image-variant iso --flake .#installIso

# Verify the ISO contents
sudo mount -o loop result/iso/nixos-*.iso mnt
ls mnt
umount mnt

# Generate Service and Network Topology Diagrams
nix build .#topology.x86_64-linux.config.output

# Build a top-level system for validation
nix build .#nixosConfigurations.${hostname}.config.system.build.toplevel
```

### Development shell

The default development shell provides the Nix language server, formatter, and
vulnerability scanner. `nix fmt` runs nixfmt, deadnix, and statix through
treefmt; `nix flake check` verifies the same rules without modifying files.
With direnv installed, allow the checked-in `.envrc` once:

```bash
direnv allow
```

Zed receives the project environment when it opens this directory, while the
explicit nixd path in the Home Manager configuration keeps the language server
working when Zed is launched from the macOS Dock or another GUI launcher.

### Vulnerability scanning

[vulnix](https://github.com/nix-community/vulnix) compares packages in a Nix
closure with CVEs from the NVD. Scan the currently running NixOS system with:

```bash
nix run .#vulnix -- --system
```

Scan the runtime closure of a host before deploying it, without creating a
temporary GC root:

```bash
nix run .#vulnix -- --closure "$(
  nix build --no-link --print-out-paths \
    .#nixosConfigurations.${hostname}.config.system.build.toplevel
)"
```

Results are candidates for investigation, not proof that a host is exploitable:
vulnix matches package names and versions heuristically and can report false
positives. Mitigate a confirmed finding by updating `flake.lock`, replacing or
overriding the affected package with a fixed version, or backporting a named
CVE patch. Whitelist only a researched false positive or accepted risk; include
the exact CVEs, an expiry date, and an issue URL so new advisories or stale
exceptions become visible.

### Home Manager

NixOS and nix-darwin hosts include Home Manager directly in their system
configurations (see `users/jml/default.nix`). There is no standalone
`home-manager switch` target; applying the system configuration always
applies the matching home configuration too:

```bash
sudo nixos-rebuild switch --flake .#lithium
```

### Editors

`users/jml/home/default.nix` installs nvf Neovim and
[Doom Emacs Unstraightened](https://github.com/marienz/nix-doom-emacs-unstraightened)
through Home Manager, including on `m5mbp`. Both editors have Rust Analyzer,
RustOwl, and a Rust toolchain available without entering a development shell.
Rust standard-library sources are supplied by Nix. In Neovim, RustOwl
highlighting starts automatically; `:Rustowl toggle` switches it off/on.

Doom's configuration lives in `users/jml/home/doom/`; rebuild the host after
changing it rather than running `doom sync`. Its Cachix cache is declared in
`flake.nix`. Neovim uses the bundled English spell dictionary and two-space
indentation for Nix/Terraform/HCL; existing language support and formatting on
save remain enabled. VS Code is no longer installed by this configuration.

### Setup a macbook

This is different from standard NixOS systems in that... it's literally not NixOS, and also
becuase the Lix distribution is better in this scenario.

Lix has a nicer install/uninstall cycle if you need that.
```bash
# https://lix.systems/install/#on-any-other-linuxmacos-system
curl -sSf -L https://install.lix.systems/lix | sh -s -- install

# https://git.lix.systems/lix-project/lix-installer#uninstalling
/nix/lix-installer uninstall

# First run of nix-darwin
sudo -H nix run nix-darwin/master#darwin-rebuild -- switch --flake .#m5mbp

# Subsequent runs of nix-darwin
sudo -H darwin-rebuild switch --flake .#m5mbp
```

## Design Goals

- **Reproducibility**: All systems can be rebuilt from this repo
- **Modularity**: Shared roles and service configuration are composed as modules
- **Security**: Minimal trust, secrets managed explicitly
- **Composability**: Roles + services enable rapid provisioning

## Directory Layout / Organization

```
├── flake.nix  # sets inputs, imports lib functions, wires hosts and users
├── lib        # functions to build flake outputs
├── hosts
│   ├── <hostname>
│   │   ├── configuration.nix  # host-specific system configuration
│   │   ├── hardware.nix       # host specific hardware configuration
│   │   ├── displays.nix       # optional: monitor facts, shared into Home Manager
│   │   └── default.nix        # entrypoint for host configuration
├── users
│   ├── <username>
│   │   ├── default.nix  # entrypoint for user configuration
│   │   └── home/default.nix  # Home Manager configuration
├── modules
│   ├── flake  # flake-parts output modules
│   └── roles  # reusable NixOS role modules
└── overlays  # Custom Nixpkgs overlays

```

## Topology

![Network and Service Topology Diagram](assets/topology/main.svg)

## References

- [@shazow](https://github.com/shazow/) and https://github.com/shazow/nixfiles/
- [@ryan4yin] and the contributors and co-authors of [nixos-and-flakes-book](https://nixos-and-flakes.thiscute.world/)
- [@Mic92] for https://github.com/Mic92/sops-nix and https://blog.thalheim.io/
- Various GitHub Projects found with searches [similar to this](https://github.com/search?q=language%3ANix+sops-nix.nixosModules.sops&type=code)
- https://nix.dev/ and https://search.nixos.org/
- https://edolstra.github.io/pubs/phd-thesis.pdf
