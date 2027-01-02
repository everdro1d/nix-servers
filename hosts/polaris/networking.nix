{ config, ... }:
let
  hostNet = toString config.dro1dSystems.networking.hostNets.polaris;
in
{
  dro1dSystems = {
    # define the internal 10.X... network polaris should offer
    # if this is updated, dont forget to update tailscale's terraform config as well
    networking = {
      hostNets.polaris = 233;
      wanInterface = "eth0"; # TODO: update for hardware
    };

    services.tailscale = {
      enable = true;
      extraSetFlags = [
        "--advertise-routes=10.${hostNet}.0.0/16"
      ];
      extraUpFlags = [
        "--advertise-tags=tag:server"
      ];
    };
  };
}
