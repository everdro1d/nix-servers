{ config, lib, pkgs, ... }:
let
  cfg = config.dro1dSystems.tools.bandwhich;
in
{
  options.dro1dSystems.tools.bandwhich.enable = lib.mkEnableOption "Enable bandwhich.";

  config = lib.mkIf cfg.enable {
    environment = {
      systemPackages = with pkgs; [
        bandwhich
      ];
    };

    security.wrappers.bandwhich = {
      source = "${pkgs.bandwhich}/bin/bandwhich";
      capabilities = "cap_sys_ptrace,cap_dac_read_search,cap_net_raw,cap_net_admin+ep";
      owner = "root";
      group = "root";
      permissions = "0755";
    };
  };
}

