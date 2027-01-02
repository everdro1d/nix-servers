{
  self,
  nixpkgs,
  home-manager,
  ...
}@inputs:
let
  inherit (nixpkgs) lib;
  inherit (lib) genAttrs attrNames filterAttrs;

  discoverDirs =
    dir:
    attrNames (
      filterAttrs (
        name: type: type == "directory" && builtins.pathExists (dir + "/${name}/default.nix")
      ) (builtins.readDir dir)
    );

  # host autodiscovery
  hostsDir = ./hosts;
  hostNames = discoverDirs hostsDir;

  # container autodiscovery
  containerDir = ./containers;
  containerNames = discoverDirs containerDir;
  containerModules = map (
    containerName: containerDir + "/${containerName}/default.nix"
  ) containerNames;

  # update list when a different system gets added
  systems = [ "x86_64-linux" ];
  forAllSystems = genAttrs systems;

  mkPkgs =
    system:
    import nixpkgs {
      inherit system;
      config.allowUnfree = true;
    };
in
{
  nixosConfigurations =
    let
      baseConfigs = genAttrs hostNames (
        hostName:
        let
          specialArgs = { inherit inputs self; };
        in
        lib.nixosSystem {
          inherit specialArgs;

          modules = [
            { networking.hostName = hostName; }

            ./modules
            inputs.nix-secrets.nixosModules.default

            home-manager.nixosModules.home-manager
            {
              # see system/home-manager module for other cfgs
              home-manager.extraSpecialArgs = specialArgs;
            }

            (hostsDir + "/${hostName}/default.nix")
            (hostsDir + "/${hostName}/hardware-configuration.nix")
          ]
          ++ containerModules;
        }
      );

      # add vms for each host
      vmConfigs = lib.mapAttrs' (
        hostName: cfg:
        lib.nameValuePair "${hostName}-vm" (
          cfg.extendModules {
            modules = [ ./vm/vmTest.nix ];
          }
        )
      ) baseConfigs;
    in
    baseConfigs // vmConfigs;

  devShells = forAllSystems (system: import ./shells { pkgs = mkPkgs system; });

  # documentation `nix build .#docs`
  packages = forAllSystems (
    system:
    import ./docs.nix {
      pkgs = mkPkgs system;
      inherit
        lib
        inputs
        self
        containerModules
        ;
    }
  );
}
