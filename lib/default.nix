{
  nixpkgs,
  inputs,
  sharedModules ? [ ],
  sharedDarwinModules ? [ ],
  sharedHomeModules ? { },
  hostInventory ? { },
  ...
}:
let
  allOverlays = import (../overlays) { inherit nixpkgs inputs; };
  mkPkgs =
    system:
    import nixpkgs {
      inherit system;
      config.allowUnfree = true;
      overlays = allOverlays;
    };
in
rec {
  inherit mkPkgs;

  mkSystem =
    {
      hostname,
      system ? "x86_64-linux",
      users ? [ ],
      extraModules ? [ ],
      extraSpecialArgs ? { },
    }:
    let
      hostModule = ../hosts/${hostname};
    in
    nixpkgs.lib.nixosSystem {
      inherit system;
      modules = [
        { nixpkgs.overlays = allOverlays; }
        inputs.home-manager.nixosModules.home-manager
        hostModule
      ]
      ++ sharedModules
      ++ map (name: ../users/${name}) users
      ++ extraModules
      ++ (if inputs ? nix-topology then [ inputs.nix-topology.nixosModules.default ] else [ ]);
      specialArgs = {
        inherit inputs hostname;
        homeManagerModules = sharedHomeModules;
      }
      // extraSpecialArgs;
    };

  mkDarwinSystem =
    {
      hostname,
      system ? "aarch64-darwin",
      users ? [ ],
      extraModules ? [ ],
      extraSpecialArgs ? { },
    }:
    inputs.nix-darwin.lib.darwinSystem {
      inherit system;
      modules = [
        { nixpkgs.overlays = allOverlays; }
        inputs.home-manager.darwinModules.home-manager
        ../hosts/${hostname}/configuration.nix
      ]
      ++ sharedDarwinModules
      ++ map (name: ../users/${name}) users
      ++ extraModules;
      specialArgs = {
        inherit inputs hostname;
        homeManagerModules = sharedHomeModules;
      }
      // extraSpecialArgs;
    };

  mkHost =
    {
      hostname,
      extraModules ? [ ],
      extraSpecialArgs ? { },
      ...
    }@overrides:
    let
      inventory = hostInventory.${hostname};
      inventoryOverrides = removeAttrs overrides [
        "hostname"
        "extraModules"
        "extraSpecialArgs"
      ];
      machine =
        inventory
        // inventoryOverrides
        // {
          inherit extraSpecialArgs;
          extraModules = (inventory.extraModules or [ ]) ++ extraModules;
        };
    in
    if machine.class == "nixos" then
      mkSystem ({ inherit hostname; } // removeAttrs machine [ "class" ])
    else if machine.class == "darwin" then
      mkDarwinSystem ({ inherit hostname; } // removeAttrs machine [ "class" ])
    else
      throw "Unsupported host class '${machine.class}' for ${hostname}";
}
