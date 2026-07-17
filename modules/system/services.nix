{ config, lib, ... }:
let
  cfg = config.dro1dSystems;
in
{
  options.dro1dSystems.services = lib.mkOption {
    type = lib.types.attrsOf (lib.types.submodule ({ ... }: {
      options = {

        description = lib.mkOption {
          type = lib.types.str;
          default = "";
        };

        group = lib.mkOption {
          type = lib.types.str;
          description = "Primary group for the service user. Must not be 'users'.";
        };

      };
    }));
    default = {};
    description = "Service users.";
  };

  config = {
    assertions = lib.concatLists (lib.mapAttrsToList (username: s: [
      {
        assertion = s.group != "users";
        message = "Service account '${username}' cannot have 'users' as its primary group.";
      }
    ]) cfg.services);

    users.groups = let
      names = lib.unique (lib.mapAttrsToList (name: s: s.group) cfg.services);
      groups = map (name: {
        name = name;
        value = {};
      }) names;
    in lib.listToAttrs groups;

    users.users = lib.mapAttrs (username: s: {
      isNormalUser = false;
      isSystemUser = true;

      description = s.description;

      group = s.group;
    }) cfg.services;
  };
}
