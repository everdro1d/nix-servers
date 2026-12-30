{ inputs, lib, ... }:
let
  # replace with nix-secrets reference
  intermediateKeyPath = "/var/lib/caddy/certs/srv-intermediate-ca.key";

  inherit (inputs.nix-secrets.private) certs;
  security.pki.certificateFiles = [ certs.root.path ];

  pagesDir = ../../pages;
  # cert onboard portal dir
  systemd.tmpfiles.rules = [
    "d /srv/cert-portal 0755 caddy caddy -"
    "C /srv/cert-portal/srv-root-ca.crt 0644 caddy caddy - ${certs.root.path}"
  ];

  sharedAssets = ''
    handle_path /shared/* {
      root * ${pagesDir}/shared
      file_server
    }
  '';

  mkCorePage = { dir, enableTemplates ? true, extraHandles ? "" }: {
    extraConfig = ''
      ${extraHandles}
      ${sharedAssets}

      handle {
        root * ${pagesDir}/${dir}
        ${lib.optionalString enableTemplates "templates" }
        file_server
      }
    '';
  };

  mkRedirect = { secure ? true, domain, status ? "307", disableCache ? true, extraHandles ? "" }: {
    extraConfig = ''
      ${extraHandles}

      handle {
        ${lib.optionalString disableCache ''header Cache-Control "no-store, no-cache, must-revalidate"''}
        redir http${lib.optionalString secure "s"}://${domain}.srv{uri} ${status}
      }
    '';
  };

  # upstreamErrors is a list of errors to intercept and use the core status pages instead of the container's given ones
  mkInternalProxy = { containerID, port ? 80, upstreamErrors ? [], extraHandles ? "" }: {
    extraConfig = ''
      ${extraHandles}

      handle {
        reverse_proxy 10.233.${containerID}.1:${port} ${lib.optionalString (upstreamErrors != []) ''{
          @upstream_error status ${lib.concatStringsSep " " upstreamErrors}
          handle_response @upstream_error {
            error {rp.status_code}
          }
        }''}
      }
    '';
  };
in
{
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
      "http://*.srv" = mkRedirect {
        domain = "cert";
        secure = false;
      };

      # test endpoint
      "test.srv".extraConfig = ''
        tls internal
        respond "HTTPS signed by Two-Tier Polaris .srv PKI!" 200
      '';

      # example service where forgejo id = 1
      # "forge.srv" = mkInternalProxy {
      #   containerID = 1;
      #   port = 8080;
      # };
    };
  };

  systemd.services.caddy = {
    after = [ "systemd-networkd.service" "network-online.target" ];
    wants = [ "systemd-networkd.service" "network-online.target" ];
  };
}
