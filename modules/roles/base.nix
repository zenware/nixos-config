let
  commonNixPolicy =
    {
      pkgs,
      lib,
      ...
    }:
    {
      nixpkgs.config.allowUnfree = true;
      nix = {
        enable = true;
        gc = {
          automatic = true;
          options = "--delete-older-than 30d";
        }
        // lib.optionalAttrs pkgs.stdenv.hostPlatform.isDarwin {
          interval = [
            {
              Weekday = 7;
              Hour = 3;
              Minute = 15;
            }
          ];
        }
        // lib.optionalAttrs pkgs.stdenv.hostPlatform.isLinux {
          dates = "weekly";
        };
        settings = {
          experimental-features = [
            "nix-command"
            "flakes"
          ];
          accept-flake-config = true;
          extra-substituters = [
            "https://nix-community.cachix.org"
            "https://nvf.cachix.org"
          ];
          extra-trusted-public-keys = [
            "nix-community.cachix.org-1:mB9FSh9qf2dCimDSUo8Zy7bkq5CX+/rkCWyvRCYg3Fs="
            "nvf.cachix.org-1:GMQWiUhZ6ux9D5CvFFMwnc2nFrUHTeGaXRlVBXo+naI="
          ];
        };
      };
    };
in
{
  # NOTE: Baseline for every NixOS host. Auto-imported and enabled by
  # default; a host can opt out with `zw.base.enable = false;` (e.g. minimal
  # appliances or rescue images).
  flake.modules.nixos.base =
    {
      config,
      pkgs,
      lib,
      ...
    }:
    {
      options.zw.base = {
        enable = lib.mkOption {
          type = lib.types.bool;
          default = true;
          description = "Baseline configuration shared by every host.";
        };
      };

      config = lib.mkIf config.zw.base.enable (
        lib.mkMerge [
          (commonNixPolicy { inherit pkgs lib; })
          {
            nix.settings.auto-optimise-store = true;

            # NOTE: Userborn manages users/groups as a systemd unit instead of the
            # `users` activation script. This moves us onto the systemd-based
            # activation path ahead of NixOS deprecating activation scripts
            # (restart/reload from activation is removed in 26.11; see
            # https://github.com/NixOS/nixpkgs/issues/475305), and lets sops-nix
            # install secrets via its systemd unit rather than the activation
            # script.
            services.userborn.enable = lib.mkDefault true;

            # NOTE: networking.domain defaults to zw.homelab.domain,
            # declared in modules/roles/homelab.nix.

            # TODO: Consider enabling automatic-timezoned on laptops that move between TZs
            time.timeZone = lib.mkDefault "America/Chicago";
            services.automatic-timezoned.enable = lib.mkDefault false;

            i18n.defaultLocale = "en_US.UTF-8";
            i18n.extraLocaleSettings = {
              LC_ADDRESS = "en_US.UTF-8";
              LC_IDENTIFICATION = "en_US.UTF-8";
              LC_MEASUREMENT = "en_US.UTF-8";
              LC_MONETARY = "en_US.UTF-8";
              LC_NAME = "en_US.UTF-8";
              LC_NUMERIC = "en_US.UTF-8";
              LC_PAPER = "en_US.UTF-8";
              LC_TELEPHONE = "en_US.UTF-8";
              LC_TIME = "en_US.UTF-8";
            };

            console.font = null; # Kernel will automatically choose a font.
            console.keyMap = "us";
            # TODO: Consider removing this or wrapping it in something to prevent it from being set when stylix is enabled.
            # 4-bit ANSI -> Catpuccin Mocha Colors: https://catppuccin.com/palette/
            # console.colors = [
            #   "11111b" # black               -> crust
            #   "f38ba8" # red                 -> red
            #   "a6e3a1" # green               -> green
            #   "fab387" # yellow              -> peach
            #   "89b4fa" # blue                -> blue
            #   "cba6f7" # magenta             -> mauve
            #   "74c7ec" # cyan                -> sapphire
            #   "6c7086" # white               -> overlay 0
            #   "313244" # bright black (gray) -> surface 0
            #   "eba0ac" # bright red          -> maroon
            #   "94e2d5" # bright green        -> teal
            #   "f9e2af" # bright yellow       -> yellow
            #   "b4befe" # bright blue         -> lavender
            #   "f5c2e7" # bright magenta      -> pink
            #   "89dceb" # bright cyan         -> sky
            #   "cdd6f4" # bright white        -> text
            # ];

            # TODO: Consider zsh for default shell.
            #users.defaultUserShell = pkgs.zsh;

            networking.firewall.enable = true;

            # NOTE: For some reason the only way to get terminfo for pkgs.contour is to build contour in full.
            # This did cause a temporary build error.
            # Reported as: https://github.com/NixOS/nixpkgs/issues/570595
            # Fixed by tracking upstream: https://github.com/NixOS/nixpkgs/pull/569719
            # I think I'd prefer most of my systems to have all terminfo on them, but I'm leaving this note here as a reminder to think about it.
            environment.enableAllTerminfo = true;
            security.sudo.keepTerminfo = true;

            # Installed on every NixOS Host.
            environment.systemPackages = with pkgs; [
              wget
              curl
              ripgrep
              comma
            ];
            programs = {
              nh.enable = true;

              # direnv?
              direnv = {
                enable = true;
                nix-direnv.enable = true;
              };
              nix-ld.enable = true; # https://github.com/nix-community/nix-ld
              less = {
                enable = true;
                # https://ascending.wordpress.com/2011/02/11/unix-tip-make-less-more-friendly/
                # https://www.topbug.net/blog/2016/09/27/make-gnu-less-more-powerful/
                envVariables = {
                  LESS = lib.concatStrings [
                    "--quit-if-one-screen "
                    "--ignore-case "
                    "--long-prompt "
                    "--raw-control-chars " # raw ANSI colors
                    "--hilite-unread " # first unread line after forward screen
                    "--tabs=4 "
                    "--no-init " # Don't use termcap init/deinit strings.
                  ];
                  # Render colors
                  # TODO: Figure out how to represent those termcap sequences properly.
                  # LESS_TERMCAP_mb="\\e[1;31m";     # begin bold
                  # LESS_TERMCAP_md="\\e[1;36m";     # begin blink
                  # LESS_TERMCAP_me="\\e[0m";        # reset bold/blink
                  # LESS_TERMCAP_so="\\e[01;44;33m"; # begin reverse video
                  # LESS_TERMCAP_se="\\e[0m";        # reset reverse video
                  # LESS_TERMCAP_us="\\e[1;32m";     # begin underline
                  # LESS_TERMCAP_ue="\\e[0m";        # reset underline
                };
              };

              git.enable = true;
              htop.enable = true;
              bat.enable = true;
              bandwhich.enable = true;

              fish.enable = true;
              command-not-found.enable = false;
              #nix-index.enable = true;

              nano.enable = false;
              neovim = {
                enable = true;
                defaultEditor = true;
                viAlias = true;
                vimAlias = true;
              };
            };

            # TODO: Make the priority compatible with building ISOs and servers.
            services.openssh.enable = lib.mkDefault false;
            # services.openssh = {
            #   enable = true;
            #   settings = {
            #     PasswordAuthentication = false;
            #     PermitRootLogin = "no";
            #   };
            # };
          }
        ]
      );
    };

  flake.modules.darwin.base = commonNixPolicy;
}
