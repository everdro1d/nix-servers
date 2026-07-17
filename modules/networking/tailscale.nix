{ config, lib, pkgs, ... }:
let
  cfg = config.dro1dSystems.networking.tailscale;
in
{
  options.dro1dSystems.networking.tailscale.enable = lib.mkEnableOption "Tailscale Server Setup";

  config = lib.mkIf cfg.enable {

    # install globally to utilize taildrop
    environment.systemPackages = with pkgs; [
      tailscale
    ];

    # see https://wiki.nixos.org/wiki/Tailscale
    services.tailscale = {
      enable = true;
      useRoutingFeatures = "server";
    };

    networking = {
      nameservers = [ "100.100.100.100" ];
      search = [ "axolotl-beardie.ts.net" ];

      firewall = {
        trustedInterfaces = [ config.services.tailscale.interfaceName ];

        # allows direct P2P conn.
        allowedUDPPorts = [ config.services.tailscale.port ];
      };
    };

    systemd = {
      services = {
        tailscaled.serviceConfig.Environment = [
          "TS_DEBUG_FIREWALL_MODE=nftables"
        ];
      };

      network.wait-online.enable = false;
    };

    boot.initrd.systemd.network.wait-online.enable = false;
  };
}
