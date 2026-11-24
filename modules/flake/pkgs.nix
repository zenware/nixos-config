{ inputs, ... }:
{
  perSystem =
    {
      lib,
      system,
      ...
    }:
    let
      pkgsWithOverlays = import inputs.nixpkgs {
        inherit system;
        overlays = import ../../overlays {
          inherit inputs;
          inherit (inputs) nixpkgs;
        };
      };
    in
    {
      _module.args.pkgs = pkgsWithOverlays;
      treefmt.programs = {
        deadnix = {
          enable = true; # Removes dead Nix code: https://github.com/astro/deadnix
          priority = 0;
        };
        nixfmt = {
          enable = true; # Nix formatter: https://github.com/NixOS/nixfmt
          package = pkgsWithOverlays.nixfmt; # RFC 166-conforming formatter
          priority = 2;
        };
        statix = {
          enable = true; # Prevents Nix anti-patterns: https://github.com/nerdypepper/statix
          priority = 1;
        };
      };
      apps.vulnix = {
        type = "app";
        program = lib.getExe pkgsWithOverlays.vulnix;
        meta.description = "Scan Nix derivations and closures for known vulnerabilities";
      };
    };
}
