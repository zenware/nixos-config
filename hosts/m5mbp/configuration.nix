{ pkgs, inputs, ... }:
{
  imports = [
    inputs.home-manager.darwinModules.home-manager
    ../../users/jml
  ];
  nixpkgs.config.allowUnfree = true;
  home-manager.backupFileExtension = ".bak";

  nix.settings.experimental-features = [
    "nix-command"
    "flakes"
  ];
  nix.settings = {
    extra-substituters = [
      "https://nix-community.cachix.org"
      "https://nvf.cachix.org"
    ];
    extra-trusted-public-keys = [
      "nix-community.cachix.org-1:mB9FSh9qf2dCimDSUo8Zy7bkq5CX+/rkCWyvRCYg3Fs="
      "nvf.cachix.org-1:GMQWiUhZ6ux9D5CvFFMwnc2nFrUHTeGaXRlVBXo+naI="
    ];
  };
  # NOTE: Matches zw.base (modules/roles/base.nix); m5mbp bypasses mkSystem's
  # sharedModules seam, so it doesn't get the role and must set this itself.
  nix.settings.accept-flake-config = true;
  # Bitwarden, Signal, Raycast? Terminal
  # Zed, Ripgrep
  environment.systemPackages = [
    pkgs.signal-desktop
    pkgs.obsidian
    pkgs.bitwarden-desktop
    pkgs.zed-editor
    pkgs.ripgrep
    pkgs.ghostty-bin
    pkgs.github-copilot-cli
    pkgs.vulkan-tools
    pkgs.aseprite
    pkgs.blender
    pkgs.famistudio
    pkgs.element-desktop
    pkgs.helix
    pkgs.mosh
  ];

  programs = {
    zsh.enable = true;
  };

  services = {
    tailscale.enable = true;
  };

  homebrew = {
    enable = true;
    enableBashIntegration = true;
    enableZshIntegration = true;
    casks = [
      "godot" # Vulkan Support
      "slack"
      "steam"
      "krita"
      "affinity"
    ];
    onActivation = {
      autoUpdate = true;
      upgrade = true;
      cleanup = "uninstall";
    };
  };

  # Auto upgrade nix pkg and daemon service
  # services.nix-daemon.enable = true;
  nix.enable = true;

  system.primaryUser = "jml";
  system.defaults = {
    dock = { };
    finder = {
      AppleShowAllExtensions = true;
      ShowPathbar = true;
      FXEnableExtensionChangeWarning = false;
    };
    NSGlobalDomain = { };
  };

  # Necessary pieces, do not edit below this line.
  nixpkgs.hostPlatform = "aarch64-darwin";
  system.stateVersion = 6;
}
