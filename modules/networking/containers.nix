{ config, lib, ... }:
let
  inherit (config.dro1dSystems.networking) hostNet;
in {
  systemd.network = {
    netdevs."10-ts-services0".netdevConfig = {
      Name = "ts-services0";
      Kind = "dummy";
    };

    networks."10-ts-services0" = {
      matchConfig.Name = "ts-services0";
      address = [ "10.${hostNet}.0.1/32" ];
      networkConfig = {
        ConfigureWithoutCarrier = true;
      };
      linkConfig = {
        RequiredForOnline = "no";
      };
    };
  };

  networking.nat = {
    enable = true;
    internalIPs = [ "10.${hostNet}.0.0/16" ];
    externalInterface = "eth0"; # match host WAN interface
  };
}
