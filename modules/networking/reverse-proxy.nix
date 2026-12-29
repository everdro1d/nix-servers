{ inputs, config, ... }:
let
  # replace with nix-secrets reference
  intermediateKeyPath = "/var/lib/caddy/certs/srv-intermediate-ca.key";

  inherit (inputs.nix-secrets.private) certs;
  inherit (config.security.nix-secrets) secrets;
in
{
  security.pki.certificateFiles = [ certs.root.path ];

  # cert onboard portal dir
  systemd.tmpfiles.rules = [
    "d /srv/cert-portal 0755 caddy caddy -"
    "C /srv/cert-portal/srv-root-ca.crt 0644 caddy caddy - ${certs.root.path}"
  ];

  services.caddy = {
    enable = true;

    globalConfig = ''
      default_bind 10.233.0.1

      pki {
        ca local {
          name "Polaris Internal .srv CA"
          root {
            cert ${certs.root.path}
          }
          intermediate {
            cert ${certs.intermediate.path}
            key ${intermediateKeyPath}
          }
        }
      }
    '';

    virtualHosts = {
      # root CA onboarding portal
      "http://cert.srv".extraConfig = ''
        root * /srv/cert-portal
        file_server
      '';

      # any unmatched http redirects to onboarding portal
      "http://*.srv".extraConfig = ''
        header Cache-Control "no-store, no-cache, must-revalidate"
        redir http://cert.srv{uri} 307
      '';

      # Temporary HTTPS test endpoint using Caddy's internal CA
      "test.srv".extraConfig = ''
        tls internal
        respond "HTTPS signed by Two-Tier Polaris .srv PKI!" 200
      '';

      # example service where forgejo id = 1
      # "forge.srv".extraConfig = ''
      #   tls /var/lib/certs/srv-ca.crt /var/lib/certs/srv-ca.key # Or 'tls internal'
      #   reverse_proxy 10.233.1.2:3000
      # '';
    };
  };

  systemd.services.caddy = {
    after = [ "systemd-networkd.service" "network-online.target" ];
    wants = [ "systemd-networkd.service" "network-online.target" ];
  };
}
