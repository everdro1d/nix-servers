{ config, lib, ... }:
with lib;
let
  meta = config.dro1dSystems.containerMeta;
in
{
  options.dro1dSystems.containers = mkOption {
    type =
      with types;
      attrsOf (
        submodule (
          { name, ... }: {
            options = {
              enable = lib.mkEnableOption "${name} container";

              host = mkOption {
                type = types.str;
                example = "polaris";
                description = "HostName of the server running this container.";
              };

              containerConfig = mkOption {
                type = types.deferredModule;
                default = { };
                description = "NixOS configuration module passed to `containers.<name>.config`.";
              };

            };
          }
        )
      );
    default = { };
    description = "Cross-host container definitions";
  };

  # container config
  config.containers = mapAttrs (_name: c: {
    autoStart = mkDefault true;
    privateNetwork = true;
    config.imports = [
      { system.stateVersion = mkDefault config.system.stateVersion; }
      c.containerConfig
    ];
  }) meta.localContainers;
}
