{
  config,
  lib,
  ...
}:
let
  svcDomain = "photos.${config.zw.homelab.domain}";
  immichMediaDir = "${config.zw.storage.tank.sharesRoot}/immich-media";
  svcPort = config.zw.servicePorts.tcp.immich;
  machineLearningPort = config.zw.servicePorts.tcp.immichMachineLearning;
  # https://docs.immich.app/install/config-file/
  # TODO: Figure out if I even want to setup the file this way, if these details are secret, when they should be built, etc.
  #jsonSettings = { server.externalDomain = "https://${svcDomain}"; };
  # TODO: Get this working without OAuth/OICD first, and then add it later...
  # oauth = {
  #   enabled = true;
  #   issuerUrl = "https://";  # TODO: the kanidm url?
  #   clientId = "immich";
  #   # NOTE: Why config.sops.placeholder was originally?
  #   clientSecret = config.sops.secrets."immich/oauth2_client_secret".path;
  #   scope = "openid email profile";
  #   signingAlgorithm = "ES256";
  #   storageLabelClaim = "email";
  #   buttonText = "Login with Kanidm";
  #   autoLaunch = true;
  #   mobileOverrideEnabled = true;
  #   mobileRedirectUri = "https://${svcDomain}/api/oauth/mobile-redirect/";
  # };
  #};
in
{

  config = {
    # NOTE: The following repo contains a highly mature immich setup on nixos.
    # https://github.com/xinyangli/nixos-config/blob/a8b5bea68caea573801ccfdb8ceacb7a8f2b0190/machines/agate/services/immich.nix
    services.caddy.virtualHosts."*.${config.zw.homelab.domain}".extraConfig =
      lib.mkIf config.zw.homelab.reverse-proxy.enable ''
        @photos host ${svcDomain}
        handle @photos {
          reverse_proxy [::1]:${toString svcPort}
        }
      '';

    # NOTE: Primarily to contain DB_PASSWORD to make it possible to backup and restore the DB.
    # sops.secrets.immich_env = {
    #   sopsFile = ../../secrets/immich.env;
    #   format = "dotenv";
    #   mode = "0440";
    #   owner = "immich";
    #   group = "immich";
    #   restartUnits = [ "immich.service" ];
    # };
    # TODO: The block below this needs uncommented.

    users.users.immich = {
      isSystemUser = true;
    };
    users.groups.immich = { };
    # NOTE: the users group gets us into /mnt/shares
    users.users.immich.extraGroups = [
      "video"
      "render"
      "media"
      "users"
    ];
    systemd.tmpfiles.rules = [
      "d ${immichMediaDir} 0770 immich immich -"
    ];

    systemd.services.immich-server = {
      requires = [ "tank-ready.service" ];
      after = [ "tank-ready.service" ];
    };

    # TODO: Setup mTLS for external / non-tailscale VPN immich access.
    # https://github.com/alangrainger/immich-public-proxy/blob/main/docs/securing-immich-with-mtls.md
    # TODO: Consider immich-public-proxy for generating "share" links
    # https://github.com/alangrainger/immich-public-proxy
    services.immich = {
      enable = true;
      openFirewall = true;
      port = svcPort;
      #secretsFile = config.sops.secrets.immich_env.path;

      mediaLocation = lib.toString immichMediaDir;
      environment = {
        IMMICH_MACHINE_LEARNING_URL = lib.mkForce "http://localhost:${toString machineLearningPort}";
        #IMMICH_CONFIG_FILE = config.sops.templates."immich.json".path;
      };
    };
    services.immich.machine-learning.environment.IMMICH_PORT = lib.mkForce (
      toString machineLearningPort
    );

    # services.kanidm.provision.systems.oauth2.immich = lib.mkIf config.zw.homelab.identity-management.enable {
    #   displayName = "immich";
    #   originUrl = "https://${svcDomain}/oauth2/oidc/callback";
    #   originLanding = "https://${svcDomain}/";
    #   basicSecretFile = config.sops.secrets."immich/oauth2_client_secret".path;
    #   scopeMaps."immich.users" = [
    #     "openid"
    #     "email"
    #     "profile"
    #   ];
    #   preferShortUsername = true;
    # };
  };
}
