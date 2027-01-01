{ inputs, config, lib, pkgs, ... }:
let
  inherit (inputs.nix-secrets.private) certs;
  inherit (config.security.nix-secrets) secrets;
  inherit (config.dro1dSystems.networking) hostNet;
  hostNetStr = toString hostNet;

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

  mkRedirect = { secure ? true, domain, status ? "307", disableCache ? true, extraHandles ? "", preserveURI ? true }: {
    extraConfig = ''
      ${extraHandles}

      handle {
        ${lib.optionalString disableCache ''header Cache-Control "no-store, no-cache, must-revalidate"''}
        redir http${lib.optionalString secure "s"}://${domain}.srv${lib.optionalString preserveURI "{uri}"} ${status}
      }
    '';
  };

  # upstreamErrors is a list of errors to intercept and use the core status pages instead of the container's given ones
  mkInternalProxy = { containerID, port ? 80, upstreamErrors ? [], extraHandles ? "" }: {
    extraConfig = ''
      ${extraHandles}

      handle {
        reverse_proxy 10.${hostNetStr}.${toString containerID}.2:${toString port} ${lib.optionalString (upstreamErrors != []) ''{
          @upstream_error status ${lib.concatStringsSep " " (map toString upstreamErrors)}
          handle_response @upstream_error {
            error {rp.status_code}
          }
        }''}
      }

      ${customErrors}
    '';
  };

  localExternalContainers = lib.filterAttrs (
    _name: c: c.host == config.networking.hostName && !c.networking.internalOnly
  ) config.dro1dSystems.containers;

  containerVHosts = lib.concatMapAttrs (_name: c: let
    baseDomain = c.networking.serve.domain;
    commonArgs = {
      containerID = c.networking.id;
      upstreamErrors = c.networking.serve.upstreamErrors;
    };

    mainVHost = {
      "${baseDomain}.srv" = mkInternalProxy (commonArgs // { port = c.networking.serve.port; });
    };

    subVHosts = lib.mapAttrs' (sub: subCfg:
      lib.nameValuePair "${sub}.${baseDomain}.srv" (mkInternalProxy (commonArgs // { port = subCfg.port; }))
    ) c.networking.serve.subdomains;
  in mainVHost // subVHosts) localExternalContainers;

  allExposedContainers = lib.sort
    (a: b: a.networking.serve.domain < b.networking.serve.domain)
    (lib.filter (c: !c.networking.internalOnly) (lib.attrValues config.dro1dSystems.containers));

  directoryJson = pkgs.writeText "services.json" (builtins.toJSON ( map (c: {
    name = c.networking.serve.humanName;
    domain = "${c.networking.serve.domain}.srv";
    url = "https://${c.networking.serve.domain}.srv";
    description = c.networking.serve.serviceDescription;
    host = c.host;
    subdomains = map (sub: {
      name = sub;
      domain = "${sub}.${c.networking.serve.domain}.srv";
      url = "https://${sub}.${c.networking.serve.domain}.srv";
    }) (lib.attrNames c.networking.serve.subdomains);
  }) allExposedContainers));
in
{
  services.caddy = {
    enable = true;

    globalConfig = ''
      default_bind 10.${hostNetStr}.0.1

      acme_ca https://ca.srv:8443/acme/acme/directory
      acme_ca_root ${certs.root.path}

      metrics {
        per_host
      }
    '';

    # TODO: re-enable when on hardware
    # environmentFile = secrets."servers/caddy/env".path;

    virtualHosts = let
      certPage = mkCorePage {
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
    in containerVHosts // {
      # root CA onboarding portal
      "http://cert.srv" = certPage;
      "https://cert.srv" = certPage;

      # ACME CRL & http redirect
      "http://ca.srv" = mkRedirect {
        domain = "cert";
        secure = false;
        extraHandles = ''
          handle /crl* {
            rewrite * /1.0/crl
            reverse_proxy https://10.${hostNetStr}.0.1:8443 {
              transport http {
                tls_trusted_ca_certs ${certs.root.path}
              }
            }
          }
        '';
      };

      # ACME info page on 443
      "ca.srv" = mkCorePage {
        dir = "ca";
        extraHandles = ''
          handle /stats.json {
            header Content-Type "application/json"
            header Cache-Control "no-store, no-cache, must-revalidate"
            root * /var/lib/ca-stats
            file_server
          }
        '';
      };

      "directory.srv" = mkCorePage {
        dir = "directory";
        extraHandles = ''
          handle /services.json {
            header Content-Type "application/json"
            header Cache-Control "no-store, no-cache, must-revalidate"
            root * ${builtins.dirOf directoryJson}
            rewrite * /${builtins.baseNameOf directoryJson}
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
    };
  };

  systemd.services.caddy = {
    after = [ "systemd-networkd.service" "network-online.target" ];
    wants = [ "systemd-networkd.service" "network-online.target" ];
  };
}
