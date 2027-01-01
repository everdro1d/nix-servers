{ config, lib, ... }:
let
  inherit (config.dro1dSystems.networking) hostNets;
  hostNetPolaris = toString hostNets.polaris;

  externalContainers = lib.filter (c: !c.networking.internalOnly) (lib.attrValues config.dro1dSystems.containers);

  coreHostRecords = map (domain:
    "        10.${toString hostNets.polaris}.0.1 ${domain}.srv"
  ) config.dro1dSystems.networking.coreDomains;

  # Generate "<ip> <domain.srv>" lines for every container and its subdomains
  # Usually ip is the reverse proxy's ip unless a service has a dedicated host.
  containerHostRecords = lib.concatMap (c: let
    targetNet = toString hostNets.${c.host};
    targetIp = "10.${targetNet}.0.1";
    domains =
      [ "${c.networking.serve.domain}.srv" ]
      ++ map (sub: "${sub}.${c.networking.serve.domain}.srv") (lib.attrNames c.networking.serve.subdomains);
  in map (d: "        ${targetIp} ${d}") domains) externalContainers;
in
{
  # polaris hosts the dns server. hostNet is used as a SSOT for the internal network.
  services.coredns = {
    enable = (config.networking.hostName == "polaris");
    config = ''
      srv:53 {
        bind 10.${hostNetPolaris}.0.1

        hosts {
${lib.concatStringsSep "\n" (coreHostRecords ++ containerHostRecords)}
          ttl 60
        }

        log
        errors
      }
    '';
  };

  # disable fallthrough in hosts as it has nowhere to fallthrough to

  # disable template so non-existent queries get ERR_PAGE_NOT_RESOLVED instead of ERR_SSL_PROTOCOL_ERROR
  # - just looks better from the client side of things
  # - alternatively allow wildcard certs and use on_demand tls in caddy as fallback `https://*.srv`
  # template IN A {
  #   match .*\.srv\.$
  #   answer "{{ .Name }} 60 IN A 10.${hostNetStr}.0.1"
  # }


  boot.kernel.sysctl."net.ipv4.ip_nonlocal_bind" = 1;

  systemd.services.coredns = {
    after = [ "systemd-networkd.service" "network-online.target" ];
    wants = [ "systemd-networkd.service" "network-online.target" ];
  };
}
