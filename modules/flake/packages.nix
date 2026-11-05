{ ... }:
{
  perSystem =
    { pkgs, ... }:
    let
      github-pull-all = pkgs.writeShellApplication {
        name = "github-pull-all";
        runtimeInputs = with pkgs; [
          coreutils
          curl
          gawk
          git
          gnugrep
          gnused
          jq
          openssh
        ];
        text = builtins.replaceStrings [ "#!/usr/bin/env bash\n" ] [ "" ] (
          builtins.readFile ../../scripts/github-pull-all.sh
        );
      };
    in
    {
      packages.github-pull-all = github-pull-all;
      apps.github-pull-all = {
        type = "app";
        program = "${github-pull-all}/bin/github-pull-all";
      };
    };
}
