{
  # NOTE: The single module for all desktop concerns: session/compositor
  # choices, display manager, audio, fonts, portals, and the common desktop
  # userland. Hosts answer two questions:
  #   "does this host have a desktop environment?"  -> zw.desktop.enable
  #   "which sessions may the login screen launch?" -> zw.desktop.sessions
  flake.modules.nixos.desktop =
    {
      config,
      lib,
      pkgs,
      inputs,
      ...
    }:
    let
      cfg = config.zw.desktop;
      sessionEnabled = session: builtins.elem session cfg.sessions;
      custom-astronaut-theme = pkgs.sddm-astronaut.override {
        embeddedTheme = "pixel_sakura";
      };
      breeze-dark-theme = pkgs.runCommand "sddm-theme-breeze-dark" { } ''
        mkdir -p "$out/share/sddm/themes/breeze-dark"
        cp -r ${pkgs.kdePackages.plasma-desktop}/share/sddm/themes/breeze/. \
          "$out/share/sddm/themes/breeze-dark/"
        cat > "$out/share/sddm/themes/breeze-dark/theme.conf.user" <<'EOF'
        [General]
        type=color
        color=#11111b
        showClock=true
        showlogo=hidden
        EOF
      '';
    in
    {
      imports = [
        inputs.niri.nixosModules.niri
        inputs.stylix.nixosModules.stylix
      ];

      options.zw.desktop = {
        enable = lib.mkEnableOption "a graphical desktop environment";
        sessions = lib.mkOption {
          type = lib.types.listOf (
            lib.types.enum [
              "hyprland"
              "niri"
              "plasma"
              "xfce"
            ]
          );
          default = [ "niri" ];
          example = [
            "niri"
            "xfce"
          ];
          description = "Desktop sessions the login screen allows the user to launch.";
        };
        defaultSession = lib.mkOption {
          type = lib.types.enum [
            "hyprland"
            "niri"
            "plasma"
            "xfce"
          ];
          default = "niri";
          description = "Session the display manager preselects. Must be one of zw.desktop.sessions.";
        };
        sddmTheme = lib.mkOption {
          type = lib.types.enum [
            "astronaut"
            "breeze-dark"
          ];
          default = "breeze-dark";
          description = "Theme displayed by SDDM.";
        };
      };

      config = lib.mkIf cfg.enable (
        lib.mkMerge [
          {
            stylix.homeManagerIntegration.autoImport = false;
          }

          {
            assertions = [
              {
                assertion = builtins.elem cfg.defaultSession cfg.sessions;
                message = "zw.desktop.defaultSession (${cfg.defaultSession}) must be one of zw.desktop.sessions";
              }
            ];
          }

          # Common desktop plumbing
          {
            services.xserver = {
              enable = true;
              xkb.layout = "us";
              displayManager.startx.enable = lib.mkDefault false;
            };

            # https://wiki.archlinux.org/title/XDG_Desktop_Portal#List_of_backends_and_interfaces
            services.dbus.enable = true;
            xdg.portal = {
              enable = true;
              extraPortals = with pkgs; [
                xdg-desktop-portal-gtk # Fallback for file picker, etc.
              ];
              xdgOpenUsePortal = true;
            };

            networking.networkmanager.enable = lib.mkDefault true;

            # Authentication Agent (polkit) - required for privilege escalation in GUI apps
            security.polkit.enable = lib.mkDefault true;

            # Keyring for storing secrets
            # TODO: Make this be KeePassXC, even if it's manual I definitely prefer that.
            services.gnome.gnome-keyring.enable = true;

            environment.sessionVariables = {
              # Hint electron apps to use wayland
              NIXOS_OZONE_WL = "1";
            };

            environment.systemPackages = with pkgs; [
              libsecret # Used for the desktop KeepassXC integration.

              # System Utilities
              yubikey-personalization

              # Display Manager Configuration Tools (for laptops)
              wlr-randr # A CLI tool for configuring monitors on Wayland (e.g., Hyprland)
              pavucontrol # Graphical Volume Mixer (PulseAudio/PipeWire)
              # gnome.file-roller -- Just use tar

              # File manager
              nautilus
              gvfs # Trash support and more

              # Wayland Utilities
              wl-clipboard
              wlr-randr
              wayland-utils

              # Screenshot and screen recording
              grim
              slurp
              wf-recorder

            ];

            # Enable dconf (System configuration database)
            # https://wiki.archlinux.org/title/GNOME#Configuration
            programs.dconf.enable = true;

            # NOTE: This is closer to being host-specific or at least, not necessary on every system which has a desktop environment.
            # udev rules for certain ahrdware (game controllers, etc.)
            # services.udev.packages = with pkgs; [ ]; # add any specific udev rules you need

            # Enable printing support (optional)
            services.printing.enable = lib.mkDefault true;

            # Scanner support (optional)
            services.saned.enable = lib.mkDefault false;

            # Flatpak support (optional)
            services.flatpak.enable = lib.mkDefault false;

            # Allow users to mount filesystems without root
            programs.fuse.userAllowOther = true;

            services.avahi.enable = lib.mkDefault true; # zeroconf/mDNS(.local)
          }

          # Audio
          {
            # For real-time audio/production consider: https://github.com/musnix/musnix
            security.rtkit.enable = lib.mkDefault true;
            services.pipewire = {
              enable = true;
              alsa.enable = true;
              alsa.support32Bit = true;
              pulse.enable = true;
              #jack.enable = true;
              wireplumber.enable = true;
            };
          }

          # Fonts
          {
            fonts = {
              enableDefaultPackages = true;
              packages = with pkgs; [
                atkinson-hyperlegible

                noto-fonts
                noto-fonts-cjk-sans
                noto-fonts-color-emoji
                liberation_ttf
                fira-code
                fira-code-symbols
                font-awesome

                nerd-fonts.fira-code
                nerd-fonts.jetbrains-mono
                nerd-fonts.iosevka
                # dejavu_fonts
              ];

              # TODO: Explore other default fonts, particularly atkinson-hyperlegible
              fontconfig = {
                defaultFonts = {
                  serif = [ "Noto Serif" ];
                  sansSerif = [ "Noto Sans" ];
                  monospace = [ "FiraCode Nerd Font" ];
                  emoji = [ "Noto Color Emoji" ];
                };
              };
            };
          }

          # Display manager (SDDM)
          {
            environment.systemPackages = [
              (pkgs.catppuccin-sddm.override {
                flavor = "mocha";
                accent = "teal";
                font = "Noto Sans";
                fontSize = "9";
                #background = "${./wallpaper.png}";
                loginBackground = true;
              })
              custom-astronaut-theme
              breeze-dark-theme
              # NOTE: Packages below here may be consumed by themes.
              pkgs.kdePackages.qtbase
              pkgs.kdePackages.qtwayland
              pkgs.kdePackages.qtmultimedia
            ];
            services.displayManager.defaultSession = cfg.defaultSession;

            services.displayManager.sddm = {
              enable = true;
              wayland.enable = true;
              theme = if cfg.sddmTheme == "astronaut" then "sddm-astronaut-theme" else "breeze-dark";
              extraPackages = [
                custom-astronaut-theme
                breeze-dark-theme
              ];
            };
          }

          # Session: hyprland
          (lib.mkIf (sessionEnabled "hyprland") {
            programs.hyprland = {
              enable = true;
              withUWSM = true;
              xwayland.enable = true;
            };

            xdg.portal.extraPortals = [ pkgs.xdg-desktop-portal-hyprland ];

            xdg.portal.config.hyprland = {
              default = [
                "hyprland"
                "gtk"
              ];
              "org.freedesktop.impl.portal.Screenshot" = [ "hyprland" ];
              "org.freedesktop.impl.portal.ScreenCast" = [ "hyprland" ];
            };

            environment.systemPackages = with pkgs; [
              xdg-desktop-portal-hyprland
              # Hyprland-specific tools
              hyprpaper
              hypridle
              hyprlock
            ];

            programs.hyprlock.enable = true;
          })

          # Session: niri
          (lib.mkIf (sessionEnabled "niri") {
            nix.settings = {
              extra-substituters = [ "https://noctalia.cachix.org" ];
              extra-trusted-public-keys = [
                "noctalia.cachix.org-1:pCOR47nnMEo5thcxNDtzWpOxNFQsBRglJzxWPp3dkU4="
              ];
            };

            # Opinionated Niri Setup - https://yalter.github.io/niri/Important-Software.html
            # Consider: https://github.com/sodiboo/niri-flake

            # NOTE: Rather than individual components, I'm going to start with a complete desktop shell if possible.
            # According to the docs there's a few options: https://yalter.github.io/niri/Getting-Started.html#desktop-environments
            # LXQt, many parts of XFCE, COSMIC + `cosmic-ext-extra-sessions`
            # And what I actually want to try out is one of DankMaterialShell or Noctalia
            programs.niri = {
              enable = true;
              package = pkgs.niri;
            };

            # KDE's polkit agent crashes here when its Kvantum QML module is
            # absent. Keep the Niri session on a self-contained Qt agent.
            systemd.user.services.niri-flake-polkit.enable = false;
            systemd.user.services.lxqt-polkit = {
              description = "LXQt PolicyKit Authentication Agent";
              after = [ "graphical-session.target" ];
              partOf = [ "graphical-session.target" ];
              wantedBy = [ "niri.service" ];
              serviceConfig = {
                ExecStart = lib.getExe pkgs.lxqt.lxqt-policykit;
                Restart = "on-failure";
                RestartSec = 1;
              };
            };

            environment.systemPackages = with pkgs; [
              inputs.noctalia.packages.${pkgs.stdenv.hostPlatform.system}.default
              xwayland-satellite
              fastfetch
            ];

            services.displayManager.sessionPackages = [ pkgs.niri ];

            # Deploy ${./config.kdl} to `~/.config/niri/config.kdl`

            # Portal - https://wiki.archlinux.org/title/XDG_Desktop_Portal#List_of_backends_and_interfaces

            # Xwayland
            # https://github.com/Supreeeme/xwayland-satellite
            #programs.xwayland.enable = lib.mkDefault true;

            # Screencasting - https://yalter.github.io/niri/Screencasting.html
            # Needs D-Bus, pipewire, `xdg-desktop-portal-gnome`? Or a portal from the above table with screencasting support
          })

          # Session: KDE Plasma
          (lib.mkIf (sessionEnabled "plasma") {
            services.desktopManager.plasma6.enable = true;
          })

          # Session: xfce
          (lib.mkIf (sessionEnabled "xfce") {
            services.xserver.desktopManager = {
              xterm.enable = false;
              xfce.enable = true;
            };
          })
        ]
      );
    };
}
