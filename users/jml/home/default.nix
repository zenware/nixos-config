{
  config,
  username ? "jml",
  pkgs,
  lib,
  ...
}:
let
  desktop = config.zw.home.desktop.enable;
in
{
  # NOTE: This file contains options that resolve under home-manager.users.<username>.
  imports = [
    ./development.nix
    ./email-linux.nix
    ./options.nix
  ];

  home = {
    inherit username;
    stateVersion = "25.05";
    sessionVariables = {
      EDITOR = "hx";
      RUST_SRC_PATH = "${pkgs.rustPlatform.rustLibSrc}";
    };

    homeDirectory =
      if pkgs.stdenv.hostPlatform.isLinux then
        lib.mkDefault "/home/${username}"
      else if pkgs.stdenv.hostPlatform.isDarwin then
        lib.mkDefault "/Users/${username}"
      else
        abort "Unsupported OS";
  };

  # TODO: Completely eradicate cfspeedtest
  # Add iperf3 to base config of all my machines?
  # Replace cfspeedtest with a different/better? cli speedtest tool?
  home.packages =
    with pkgs;
    # linux only
    # TODO: Add a test for linux + desktop environment
    (lib.optionals pkgs.stdenv.hostPlatform.isLinux [
      cfspeedtest
    ])
    # linux + desktop manager
    #++ (lib.optionals (pkgs.stdenv.HostPlatform.isLinux && osConfig.services.desktopManager.enabled != null)
    #[
    #  firefox
    #])
    # darwin only
    ++ (lib.optionals pkgs.stdenv.hostPlatform.isDarwin [
      cfspeedtest
      ripgrep
    ]);

  programs = {
    home-manager.enable = true;
    direnv = {
      enable = true;
      nix-direnv.enable = true;
    };
    fish.enable = true;
    bat.enable = true;
    fzf.enable = true;
    jq.enable = true;
    btop.enable = true;
    zellij.enable = true;

    # Matrix Chat Apps
    element-desktop.enable = desktop;
    #nheko.settings = true;

    # Additions from Windows
    obsidian.enable = desktop;
    keepassxc.enable = desktop;
    #wezterm.enable = true;
    gpg.enable = true;
    # onedrive.enable = true;
    # thunderbird.enable = true;
    # vdirsyncer.enable = true;
    nushell = {
      enable = true;
      loadSessionVariables = true;
    };
    zoxide.enable = true;
    fd.enable = true;

    obs-studio.enable = desktop && pkgs.stdenv.hostPlatform.isLinux; # TODO: Issue on aarch64-darwin;
    ghostty.enable = desktop; # TODO: Issue on aarch64-darwin;
    ghostty.package =
      if pkgs.stdenv.hostPlatform.isLinux then
        pkgs.ghostty
      else if pkgs.stdenv.hostPlatform.isDarwin then
        pkgs.ghostty-bin
      else
        abort "Unsupported OS";
    ghostty.enableBashIntegration = true;
    ghostty.enableZshIntegration = true;
    ghostty.enableFishIntegration = true;
  };

  programs.starship = {
    enable = true;
    settings = {
      add_newline = false;
      line_break.disabled = true;
      aws.disabled = true;
      gcloud.disabled = true;
    };
  };
}
