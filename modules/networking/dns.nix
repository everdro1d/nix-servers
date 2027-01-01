{ config, lib, ... }:
let
  inherit (config.dro1dSystems.networking) hostNets;
  hostNetPolaris = toString hostNets.polaris;

  # includes both main domains and www subdomains
  coreHostRecords = map (domain:
    "        10.${toString hostNets.polaris}.0.1 ${domain}"
  ) (config.dro1dSystems.networking.collectedCoreDomains);

  # Generate "<ip> <domain.srv>" lines for every external container and its subdomains
  # Usually ip is the reverse proxy's ip unless a service has a dedicated host.
  containerHostRecords = lib.concatMap (c: let
    targetNet = toString hostNets.${c.host};
    targetIp = "10.${targetNet}.0.1";
  in map (d: "        ${targetIp} ${d}") c.networking.serve.collectedDomains) config.dro1dSystems.containerMeta.externalContainers;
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
