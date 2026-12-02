{ config, inputs, ... }:
let
  zwLib = import ../../lib {
    inherit inputs;
    inherit (inputs) nixpkgs;
    hostInventory = import ../../hosts { inherit inputs; };
    # NOTE: The dendritic seam — every class-specific module is imported
    # into hosts of that class, including hosts built by nixos-secrets.
    sharedModules = builtins.attrValues config.flake.modules.nixos;
    sharedDarwinModules = builtins.attrValues config.flake.modules.darwin;
    sharedHomeModules = config.flake.modules.homeManager;
  };
in
{
  flake.lib = {
    inherit (zwLib) mkDarwinSystem mkHost mkSystem;
    hostInventory = import ../../hosts { inherit inputs; };
  };
}
