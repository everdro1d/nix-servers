{ self, config, lib, pkgs, ... }:
let
  inherit (lib) mkIf mkEnableOption mkOption types;
  cfg = config.dro1dSystems.networking;
in
{
  options.dro1dSystems.networking = {
    notify = {
      enable = mkEnableOption "Notify on networkmanager events (connect/disconnect).";
    };

    hostNets = mkOption {
      type = with types; types.attrsOf int;
      default = { };
      example = {
        polaris = 233;
        pleiades = 234;
      };
      description = "Mapping of hostName to its 10.\${hostNet}.x.x Network to use for containers.";
    };

    hostNet = mkOption {
      type = types.int;
      default = cfg.hostNets.${config.networking.hostName};
      defaultText = "config.dro1dSystems.networking.hostNets.\${config.networking.hostName}";
      description = "10.\${hostNet}.x.x Network to use for containers on this host.";
    };

    wanInterface = mkOption {
      type = types.str;
      example = "enp3s0";
      description = "Primary WAN/LAN network interface used for outbound container NAT.";
    };

    # read only SSOT stuff

    coreDomains = mkOption {
      type = with types; listOf str;
      readOnly = true;
      description = "Restricted domains used for core services.";
    };

    collectedCoreDomains = mkOption {
      type = with types; listOf str;
      readOnly = true;
      description = "FQDNs of all restricted domains used for core services (incl. www subdomains).";
    };
  };

  config = {

    # SSOT. coreDomains defined in reverse-proxy.nix based on corePages' attrNames
    dro1dSystems.networking.collectedCoreDomains = lib.concatMap (domain: [ "${domain}.srv" "www.${domain}.srv" ]) config.dro1dSystems.networking.coreDomains;

    networking = {
      enableIPv6      = true;
      nftables.enable = true;

      useNetworkd = true;
      useDHCP = false; # let networkd manage it

      networkmanager.enable = false;
    };

    systemd.network = {
      enable = true;

      # router default dns
      # disable for anything but .lan to avoid leaks
      networks."99-ethernet-default" = {
        matchConfig.Name = "en* eth*";

        networkConfig = {
          DHCP = "yes";
          IPv6AcceptRA = true;

          DNSSEC = false;
          DNSOverTLS = false;

          Domains = [ "~lan" ];
        };

        dhcpV4Config.UseDNS = true;
        ipv6AcceptRAConfig.UseDNS = true;
      };

      # srv internal dns
      networks."10-srv-dns" = {
        matchConfig.Name = "lo";
        linkConfig.Unmanaged = "no";
        networkConfig = {
          DNS = [ "10.${toString cfg.hostNet}.0.1" ];
          DNSSEC = false;
          Domains = [ "~srv" ];
          KeepConfiguration = "static";
        };
      };
    };

    services.resolved = {
      enable = true;
      settings.Resolve = {
        DNS = [
          "9.9.9.9#dns.quad9.net"
          "2620:fe::fe#dns.quad9.net"
        ];
        FallbackDNS = [
          "149.112.112.112#dns.quad9.net"
          "2620:fe::9#dns.quad9.net"
        ];
        # alternatively "allow-downgrade". Has some problems though and Q9
        # already does auth checks anyway.
        DNSSEC = "true";
        # consider setting opportunistic on portable systems for captive portals and unsupported internal DNS
        # Has some follow-up problems in regard to maintaining secure connections if it fails once
        DNSOverTLS = "true";
        Domains = [ "~." ];
      };
    };
  };
}
