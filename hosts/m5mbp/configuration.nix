{ pkgs, ... }:
{
  home-manager.backupFileExtension = ".bak";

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
      "golangci-lint"
      "gh"
      "discord"
    ];
    onActivation = {
      autoUpdate = true;
      upgrade = true;
      cleanup = "uninstall";
    };
  };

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
