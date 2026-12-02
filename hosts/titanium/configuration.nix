{
  pkgs,
  ...
}:
{
  powerManagement.enable = false;
  networking.hostName = "titanium";
  networking.networkmanager.enable = true;
  networking.useDHCP = false;
  environment.systemPackages = with pkgs; [
    sbctl # Secure-Boot
    helix
    discord
    signal-desktop
    obs-studio
    halloy # IRC
    gimp3
  ];
  home-manager.users.jml.programs.chromium.enable = true;
  programs.chromium = {
    enable = true;
    defaultSearchProviderEnabled = true;
    defaultSearchProviderSearchURL = "https://duckduckgo.com/?q={searchTerms}";
    defaultSearchProviderSuggestURL = "https://duckduckgo.com/ac/?q={searchTerms}&type=list";
    extraOpts = {
      BlockThirdPartyCookies = true;
      DefaultBrowserSettingEnabled = false;
      DefaultSearchProviderKeyword = "duckduckgo.com";
      DefaultSearchProviderName = "DuckDuckGo";
      MetricsReportingEnabled = false;
      PromotionalTabsEnabled = false;
      RestoreOnStartup = 1;
      UrlKeyedAnonymizedDataCollectionEnabled = false;
    };
  };
  # Hardware Specific programs...
  #programs.ryzen-monitor-ng.enable = true;
  #programs.rog-control-center.enable = true;
  services.openssh = {
    enable = true;
    settings = {
      PasswordAuthentication = false;
      KbdInteractiveAuthentication = false;
      PermitRootLogin = "no";
    };
  };
  services.tailscale.enable = true;
  services.btrfs.autoScrub = {
    enable = true;
    interval = "monthly";
  };
  services.fwupd.enable = true;
  networking.firewall.trustedInterfaces = [ "tailscale0" ];
  nix.settings = {
    extra-substituters = [ "https://microvm.cachix.org" ];
    extra-trusted-public-keys = [
      "microvm.cachix.org-1:oXnBc6hRE3eX5rSYdRyMYXnfzcCxC7yKPTbZXALsqys="
    ];
  };
  system.stateVersion = "25.11";
}
