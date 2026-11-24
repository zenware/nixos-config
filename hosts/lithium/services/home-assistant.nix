{ config, lib, ... }:
let
  homelabDomain = config.zw.homelab.domain;
  svcDomain = "home.${homelabDomain}";
  svcPort = config.zw.servicePorts.tcp.homeAssistant;
  configDir = "${config.zw.storage.tank.servicesRoot}/home-assistant";
in
{
  services.caddy.virtualHosts."*.${homelabDomain}".extraConfig =
    lib.mkIf config.zw.homelab.reverse-proxy.enable ''
      @home host ${svcDomain}
      handle @home {
        reverse_proxy 127.0.0.1:${toString svcPort}
      }
    '';

  systemd.tmpfiles.rules = [
    "d ${configDir} 0750 hass hass -"
  ];

  systemd.services.home-assistant = {
    requires = [ "tank-ready.service" ];
    after = [ "tank-ready.service" ];
  };

  services.home-assistant = {
    enable = true;
    inherit configDir;
    extraComponents = [
      "august"
      "awair"
      "cast"
      "hue"
      "midea"
      "yalexs_ble"
    ];
    config = {
      homeassistant = {
        name = "Home";
        unit_system = "us_customary";
        time_zone = config.time.timeZone;
      };
      http = {
        server_host = "127.0.0.1";
        server_port = svcPort;
        use_x_forwarded_for = true;
        trusted_proxies = [ "127.0.0.1" ];
      };
    };
  };
}
