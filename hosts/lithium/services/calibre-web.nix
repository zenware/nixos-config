{
  config,
  lib,
  ...
}:
let
  homelabDomain = config.zw.homelab.domain;
  #certDir = config.security.acme.certs."${homelabDomain}".directory;
  svcDomain = "books.${homelabDomain}";
  svcHttpPort = config.services.calibre-web.listen.port;
  web_data_dir = "calibre-web";
  library_path = "${config.zw.storage.tank.mediaRoot}/library/books";
  #library_path = "/var/lib/calibre-library";
in
{
  users.users.calibre-web.extraGroups = [ "media" ];

  systemd.tmpfiles.rules = [
    "d ${config.zw.storage.tank.mediaRoot}/library 2775 root media -"
    "d ${library_path} 2770 root media -"
  ];

  systemd.services.calibre-web = {
    requires = [ "tank-ready.service" ];
    after = [ "tank-ready.service" ];
  };

  services.caddy.virtualHosts."*.${homelabDomain}".extraConfig =
    lib.mkIf config.zw.homelab.reverse-proxy.enable ''
      @books host ${svcDomain}
      handle @books {
        reverse_proxy localhost:${toString svcHttpPort}
      }
    '';

  # reverse_proxy :${toString svcHttpPort}
  #   encode {
  #     zstd
  #     gzip
  #     minimum_length 1024
  #   }
  # '';

  # NOTE: Needs some manual setup in Web-UI and I ecountered issues connecting even with firewall enabled.
  # The following command is what I used to forward the port:
  # ssh -f -N -L localhost:8883:localhost:8883 jml@lithium
  services.calibre-web = {
    enable = true;
    listen.port = config.zw.servicePorts.tcp.calibreWeb;
    # NOTE: Don't need to open calibre-web port, it's served by reverse_proxy
    openFirewall = true; # TODO: Temporarily opened to allow configuration from inside my network.

    user = "calibre-web";
    group = "calibre-web";

    # Either absolute path or directory name under "/var/lib"
    dataDir = web_data_dir;

    options = {
      enableBookUploading = true;
      enableBookConversion = true;
      # NOTE: If I don't already have an extant calibreLibrary, I need to leave this null or the app won't launch.
      calibreLibrary = library_path;
    };
  };
}
