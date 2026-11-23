{ inputs, ... }:
{
  imports = [
    inputs.flake-parts.flakeModules.modules
    inputs.home-manager.flakeModules.home-manager
    inputs.nix-topology.flakeModule
    inputs.treefmt-nix.flakeModule
  ];
}
