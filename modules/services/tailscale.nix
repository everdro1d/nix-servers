{
  config,
  lib,
  pkgs,
  ...
}:
let
  inherit (lib)
    mkIf
    mkEnableOption
    mkOption
    types
    ;
  cfg = config.dro1dSystems.services.tailscale;
in
{
  options.dro1dSystems.services.tailscale = {
    enable = mkEnableOption "Tailscale enable & setup";
    extraSetFlags = mkOption {
      type = with types; listOf str;
      default = [ ];
      description = "Extra set flags to be applied to the tailscale daemon.";
    };
    extraUpFlags = mkOption {
      type = with types; listOf str;
      default = [ ];
      description = "Extra up flags to be applied to the tailscale daemon.";
    };
  };

  config = mkIf cfg.enable {

    # install globally to utilize taildrop
    environment = {
      systemPackages = with pkgs; [
        tailscale
      ];

      shellAliases = {
        "tsend" = "tailscale file cp";
        "tget" = "tailscale file get";
      };
    };

    # see https://wiki.nixos.org/wiki/Tailscale
    services.tailscale = {
      enable = true;
      useRoutingFeatures = "server";
      extraSetFlags = cfg.extraSetFlags;
      extraUpFlags = cfg.extraUpFlags;
      authKeyFile = config.security.nix-secrets.secrets."servers/infra/ts-server-key".path;
    };

    networking = {
      # since override is enabled dont set these statically
      # nameservers = [ "100.100.100.100" "fd7a:115c:a1e0::53" ];
      # search = [ "axolotl-beardie.ts.net" ];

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
