{ config, lib, ... }:
let
  cfg = config.dro1dSystems.containers.forgejo;
in {
  options.dro1dSystems.containers.forgejo = {
    enable = lib.mkEnableOption "Forgejo container";
  };

  config = lib.mkIf cfg.enable {
    # containers.forgejo = {
    #   autoStart = true;
    #   privateNetwork = true;
    # };
  };
}
