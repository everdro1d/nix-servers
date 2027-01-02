{ config, lib, ... }:
with lib;
let
  inherit (inputs.nix-secrets.private) certs;

  cfg = config.dro1dSystems.containers;
  meta = config.dro1dSystems.containerMeta;

  allContainers = attrValues cfg;
  restrictedLocalContainers = filter (c: c.networking.outboundAccess != "unrestricted") (
    attrValues meta.localContainers
  );

  mkOutboundRule =
    c:
    let
      cIp = "10.${hostNetStr}.${toString c.networking.id}.2";
      mode = c.networking.outboundAccess;
    in
    if mode == "none" then
      ''
        ip saddr ${cIp} drop
      ''
    else if mode == "internal" then
      ''
        ip saddr ${cIp} ip daddr != 10.${hostNetStr}.0.0/16 drop
      ''
    else if mode == "lan" then
      ''
        ip saddr ${cIp} oifname "tailscale0" drop
        ip saddr ${cIp} ip daddr { 10.0.0.0/8, 172.16.0.0/12, 192.168.0.0/16 } accept
        ip saddr ${cIp} drop
      ''
    else if mode == "tailscale" then
      ''
        ip saddr ${cIp} ip daddr 10.${hostNetStr}.0.0/16 accept
        ip saddr ${cIp} oifname "tailscale0" accept
        ip saddr ${cIp} drop
      ''
    else
      "";

  forbiddenDomains = config.dro1dSystems.networking.coreDomains;

  # check if any container's domain uses a forbidden domain
  usedForbiddenDomains = filter (
    c: elem c.networking.serve.domain forbiddenDomains
  ) meta.externalContainers;

  # check for duplicate container IDs per host
  containersByHost = groupBy (c: c.host) allContainers;
  duplicateIdsByHost = filterAttrs (
    _host: containers:
    let
      ids = map (c: c.networking.id) containers;
    in
    length ids != length (unique ids)
  ) containersByHost;

  # check domains are nodes rather than FQDNs
  invalidDomainContainers = filter (
    c:
    let
      d = c.networking.serve.domain;
      subs = (lib.attrNames c.networking.serve.subdomains);
      badBase = d == "" || hasInfix "." d;
      badSubs = any (s: s == "" || hasInfix "." s) subs;
    in
    badBase || badSubs
  ) meta.externalContainers;

  hasUniqueDomains = length meta.allCollectedDomains == length (unique meta.allCollectedDomains);

  inherit (config.dro1dSystems.networking) hostNet;
  hostNetStr = toString hostNet;
in
{
  options.dro1dSystems = {
    containers = mkOption {
      type =
        with types;
        attrsOf (
          submodule (
            { config, ... }: {
              options = {
                networking = {
                  id = mkOption {
                    type = types.int;
                    description = "Container ID used for internal networking.";
                  };

                  internalOnly = mkOption {
                    type = types.bool;
                    default = false;
                    description = "Whether the container should be assigned a domain in CoreDNS/Caddy.";
                  };

                  outboundAccess = mkOption {
                    type = types.enum [
                      "none"
                      "internal"
                      "lan"
                      "tailscale"
                      "unrestricted"
                    ];
                    # this should be lowest necessary access. dont define default so we dont forget to define it.
                    description = ''
                      Controls outbound network access initiated by the container:
                      - `none`:         Blocks all new outbound connections (still replies to inbound requests from Caddy/host).
                      - `internal`:     Allows connections only to the same host's 10.''${hostNet}.0.0/16 container network.
                      - `lan`:          Allows same-host 10.''${hostNet}.0.0/16 plus LAN subnets (blocks public internet and Tailscale).
                      - `tailscale`:    Allows same-host 10.''${hostNet}.0.0/16 plus Tailscale CGNAT IPs (100.64.0.0/10) and tailscale0 (careful of exit nodes).
                      - `unrestricted`: Full outbound access including WAN/internet.
                    '';
                  };

                  serve = {

                    domain = mkOption (
                      {
                        type = types.str;
                        example = "forgejo";
                        description = "Main domain that the container should register (where it serves content). Ignored if `internalOnly` is true.";
                      }
                      // lib.optionalAttrs config.networking.internalOnly { default = "internal"; }
                    );

                    port = mkOption (
                      {
                        type = types.port;
                        description = "The port the main domain points to (usually 80 or 443).";
                      }
                      // lib.optionalAttrs config.networking.internalOnly { default = 80; }
                    );

                    enableW3Redirect = mkOption {
                      type = types.bool;
                      default = true;
                      description = "Whether to automatically create a 308 redirect from `www.\${domain}.srv` to `\${domain}.srv`";
                    };

                    subdomains = mkOption {
                      type =
                        with types;
                        attrsOf (submodule {
                          options = {

                            port = mkOption {
                              type = port;
                              description = "The internal port for this subdomain.";
                            };

                          };
                        });
                      default = { };
                      example = {
                        api.port = 9100;
                        auth.port = 6100;
                      };
                      description = "A set of subdomain configurations the container should register.";
                    };

                    upstreamErrors = mkOption {
                      type = with types; listOf int;
                      default = [ ];
                      description = "HTTP status codes to intercept with Caddy's error pages.";
                    };

                  };
                };
              };

            }
          )
        );
    };
  };

  config = {
    assertions = [
      {
        assertion = duplicateIdsByHost == { };
        message = "dro1dSystems.containers: Duplicate container `networking.id` found on host(s): ${concatStringsSep ", " (attrNames duplicateIdsByHost)}.";
      }
      {
        assertion = all (c: c.networking.id >= 1 && c.networking.id <= 254) allContainers;
        message = "dro1dSystems.containers: Container `networking.id` out of bounds. Must be within 1 and 254.";
      }
      {
        assertion = invalidDomainContainers == [ ];
        message = "dro1dSystems.containers: `networking.serve.domain` and `subdomains` must be non-empty single labels without '.' characters.";
      }
      {
        assertion = hasUniqueDomains;
        message = "dro1dSystems.containers: Duplicate `networking.serve.domain` (or subdomain) detected across hosts.";
      }
      {
        assertion = usedForbiddenDomains == [ ];
        message = "dro1dSystems.containers: Container(s) cannot use reserved domain(s): ${
          concatStringsSep ", " (map (c: c.networking.serve.domain) usedForbiddenDomains)
        }.";
      }
    ];

    # Container Networking Stack Configuration
    systemd.network = {
      netdevs."10-ts-services0".netdevConfig = {
        Name = "ts-services0";
        Kind = "dummy";
      };

      networks."10-ts-services0" = {
        matchConfig.Name = "ts-services0";
        address = [ "10.${hostNetStr}.0.1/32" ];
        networkConfig = {
          ConfigureWithoutCarrier = true;
        };
        linkConfig = {
          RequiredForOnline = "no";
        };
      };
    };

    # essentially, this lets containers connect to the public internet using the
    # server's IP as the 10.x.x.x range of IPs gets blocked at the router
    # specifying the external interface locks where it can exit from (kinda)
    networking = {
      nat = {
        enable = true;
        internalIPs = [ "10.${hostNetStr}.0.0/16" ];
        externalInterface = config.dro1dSystems.networking.wanInterface;
      };

      # this follows the rules defined in mkOutboundRule while always allowing
      # inbound connections
      nftables.tables."container-outbound-access" = mkIf (restrictedLocalContainers != [ ]) {
        family = "inet";
        content = ''
          chain forward {
            type filter hook forward priority filter - 10; policy accept;

            ct state established,related accept

            ${concatMapStringsSep "\n" mkOutboundRule restrictedLocalContainers}
          }
        '';
      };
    };

    # container config
    containers = mapAttrs (
      _name: c:
      let
        idStr = toString c.networking.id;
      in
      {
        hostAddress = "10.${hostNetStr}.${idStr}.1";
        localAddress = "10.${hostNetStr}.${idStr}.2";
        config = {
          security.pki.certificateFiles =
            [ ]
            # export the CA's root cert to containers with at least internal access
            # enables https on internal domains
            ++ optional (c.networking.outboundAccess != "none") certs.root.path;
          networking.firewall.allowedTCPPorts = [
            c.networking.serve.port
          ]
          ++ mapAttrsToList (_: subdomain: subdomain.port) c.networking.serve.subdomains;
        };
      }
    ) meta.localContainers;
  };
}
