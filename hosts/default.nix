{ inputs }:
{
  titanium = {
    class = "nixos";
    system = "x86_64-linux";
    users = [ "jml" ];
    extraModules = [
      inputs.determinate.nixosModules.default
      inputs.microvm.nixosModules.host
    ];
  };

  lithium = {
    class = "nixos";
    system = "x86_64-linux";
    users = [
      "jml"
      "breakglass"
    ];
  };

  cobalt = {
    class = "nixos";
    system = "x86_64-linux";
    users = [ "jml" ];
  };

  neon = {
    class = "nixos";
    system = "x86_64-linux";
    users = [ "jml" ];
  };

  m5mbp = {
    class = "darwin";
    system = "aarch64-darwin";
    users = [ "jml" ];
  };
}
