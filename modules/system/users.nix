{ config, lib, ... }:
let
  cfg = config.dro1dSystems;
in
{
  options.dro1dSystems.users = lib.mkOption {
    type = lib.types.attrsOf (lib.types.submodule ({ name, ... }: {
      options = {

        trusted = lib.mkOption {
          type = lib.types.bool;
          default = false;
        };

        description = lib.mkOption {
          type = lib.types.str;
          default = "${name}";
        };

        extraGroups = lib.mkOption {
          type = lib.types.listOf lib.types.singleLineStr;
          default = [];
        };

        identity = lib.mkOption {
          type = lib.types.submodule ({ ... }: {
            options = {

              username = lib.mkOption {
                type = lib.types.str;
                default = name;
                description = "User identity name (used for: git, etc.).";
              };

              email = lib.mkOption {
                type = lib.types.str;
                description = "User identity email (used for: git, etc.).";
              };

              keys = lib.mkOption {
                type = lib.types.listOf lib.types.singleLineStr;
                default = [];
                description = "Public keys to add to the user's authorized keys file.";
              };
            };
          });
          default = {};
        };
      };
    }));

    default = {};
    description = "Standard users and profiles.";
  };

  config = {
    users.users = lib.mapAttrs (username: u: {
        isNormalUser = true;
        isSystemUser = false;

        description = u.description;

        group = "users";

        extraGroups =
          []
          ++ (lib.optionals u.trusted [ "wheel" "networkmanager" ])
          ++ u.extraGroups;

        openssh.authorizedKeys.keys = u.identity.keys;

    }) cfg.users;
  };
}
