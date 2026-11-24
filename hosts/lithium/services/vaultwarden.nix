{ config, lib, ... }:
let
  homelabDomain = config.zw.homelab.domain;
  svcDomain = "vault.${homelabDomain}";
  svcPort = config.zw.servicePorts.tcp.vaultwarden;
  backupDir = "${config.zw.storage.tank.backupsRoot}/vaultwarden";
in
{
  services.caddy.virtualHosts."*.${homelabDomain}".extraConfig =
    lib.mkIf config.zw.homelab.reverse-proxy.enable ''
      @vault host ${svcDomain}
      handle @vault {
        reverse_proxy 127.0.0.1:${toString svcPort}
      }
    '';

  systemd.tmpfiles.rules = [
    "d ${backupDir} 0750 vaultwarden vaultwarden -"
  ];

  systemd.services.backup-vaultwarden = {
    requires = [ "tank-ready.service" ];
    after = [ "tank-ready.service" ];
  };

  services.vaultwarden = {
    enable = true;
    domain = svcDomain;
    inherit backupDir;
    config = {
      ROCKET_ADDRESS = "127.0.0.1";
      ROCKET_PORT = svcPort;
      SIGNUPS_ALLOWED = false;
      SHOW_PASSWORD_HINT = false;
      ENABLE_WEBSOCKET = true;
    };
  };
}
