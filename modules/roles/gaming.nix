{
  flake.modules.nixos.gaming =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    {
      options = {
        zw.gaming.enable = lib.mkEnableOption "Enable Gaming";
      };

      # https://wiki.nixos.org/wiki/Category:Gaming
      config = lib.mkIf config.zw.gaming.enable {
        environment.sessionVariables = {
          __GL_SHADER_DISK_CACHE_SIZE = "17179869184";
          __GL_SHADER_DISK_CACHE_SKIP_CLEANUP = "1";
        };

        # NVIDIA does not create an explicit shader cache path. Overwatch's
        # Steam launch options use:
        # env __GL_SHADER_DISK_CACHE_PATH=/home/jml/.cache/nvidia-overwatch __GL_SHADER_DISK_CACHE_APP_NAME=overwatch __GL_SHADER_DISK_CACHE_SIZE=17179869184 __GL_SHADER_DISK_CACHE_SKIP_CLEANUP=1 gamemoderun mangohud %command%
        systemd.user.tmpfiles.rules = [
          "d %h/.cache/nvidia-overwatch 0700 - - -"
        ];

        environment.systemPackages = with pkgs; [
          mangohud
          protonup-qt
          lutris # TODO: Having an issue after flake update
          bottles
          heroic
        ];
        programs.steam = {
          enable = true;
          remotePlay.openFirewall = true;
          localNetworkGameTransfers.openFirewall = true;
          protontricks.enable = true;
          gamescopeSession.enable = true;
        };

        programs.gamemode.enable = true;
        programs.gamescope = {
          enable = true;
          capSysNice = true;
        };
      };
    };
}
