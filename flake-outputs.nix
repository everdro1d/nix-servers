{
  self,
  nixpkgs,
  home-manager,
  ...
}
@inputs:
  let
  lib = nixpkgs.lib;
  hostsDir = ./hosts;

  hostNames = lib.attrNames (lib.filterAttrs (hostName: type:
    type == "directory" && builtins.pathExists "${hostsDir}/${hostName}/default.nix"
  ) (builtins.readDir hostsDir));
in {
  nixosConfigurations = lib.genAttrs hostNames (hostName:
    let specialArgs = { inherit inputs self hostName; };
    in nixpkgs.lib.nixosSystem {
      inherit specialArgs;

      modules = [
        (self + /modules)

        home-manager.nixosModules.home-manager {
          home-manager.useGlobalPkgs = true;
          home-manager.useUserPackages = true;

          home-manager.backupFileExtension = "backup";
          home-manager.extraSpecialArgs = specialArgs;
        }

        (hostsDir + "/${hostName}")
      ];
    }
  );
}
