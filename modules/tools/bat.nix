{ config, lib, pkgs, ... }:
let
  cfg = config.dro1dSystems.tools.bat;
  users = config.dro1dSystems.users;
in
{
  options.dro1dSystems.tools.bat.enable = lib.mkEnableOption "Enable bat.";

  config = lib.mkIf cfg.enable {
    environment = {
      systemPackages = with pkgs; [
        bat
      ];

      shellAliases = {
      };
    };

    home-manager.users = lib.mapAttrs (username: u: {
      programs.bat = {
        enable = true;
        config = {
          theme = "ansi";
          color = "always";
          style = "numbers";
        };
      };
    }) users;
  };
}
