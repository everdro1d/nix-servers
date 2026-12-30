{ inputs, config, lib, ... }:
let
  inherit (inputs.nix-secrets.private) certs;
  inherit (config.dro1dSystems.networking) hostNet;

  pagesDir = ../../pages;

  customErrors = ''
    handle_errors {
      root * ${pagesDir + "/http"}
      rewrite * /error.html
      templates
      file_server
    }
  '';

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

      ${customErrors}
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
        reverse_proxy 10.${hostNet}.${containerID}.1:${port} ${lib.optionalString (upstreamErrors != []) ''{
          @upstream_error status ${lib.concatStringsSep " " upstreamErrors}
          handle_response @upstream_error {
            error {rp.status_code}
          }
        }''}
      }

      ${customErrors}
    '';
  };
in
{
  services.caddy = {
    enable = true;

    globalConfig = ''
      default_bind 10.${hostNet}.0.1

      acme_ca https://ca.srv:8443/acme/acme/directory
      acme_ca_root ${certs.root.path}
      }
    '';


    virtualHosts = {
      # root CA onboarding portal
      "http://cert.srv" = mkCorePage {
        dir = "cert";
        extraHandles = ''
          handle /srv-root-ca.crt {
            header Content-Type "application/x-x509-ca-cert"
            header Content-Disposition "attachment; filename=\"srv-root-ca.crt\""
            root * ${builtins.dirOf certs.root.path}
            file_server
          }
        '';
      };

      # ACME CRL & http redirect
      "http://ca.srv" = mkRedirect {
        domain = "cert";
        secure = false;
        extraHandles = ''
          handle /crl* {
            rewrite * /1.0/crl
            reverse_proxy https://10.${hostNet}.0.1:8443 {
              transport http {
                tls_trusted_ca_certs ${certs.root.path}
              }
            }
          }
        '';
      };

      # ACME info page on 443
      "https://ca.srv" = mkCorePage {
        dir = "ca";
        extraHandles = ''
          handle /stats.json {
            header Cache-Control "no-store, no-cache, must-revalidate"
            root * /var/lib/ca-stats
            file_server
          }
        '';
      };

      # any unmatched http redirects to onboarding portal
      "http://*.srv" = mkRedirect {
        domain = "cert";
        secure = false;
      };

      # test endpoint
      # "test.srv".extraConfig = ''
      #   ${customErrors}
      #   reverse_proxy 10.233.1.2:3000
      # '';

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
