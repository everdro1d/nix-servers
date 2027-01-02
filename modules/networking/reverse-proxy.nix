{
  inputs,
  config,
  lib,
  pkgs,
  ...
}:
let
  inherit (inputs.nix-secrets.private) certs;
  inherit (config.security.nix-secrets) secrets;
  inherit (config.dro1dSystems.networking) hostNet;
  inherit (config.dro1dSystems.containerMeta) localExternalContainers;
  hostNetStr = toString hostNet;

  pagesDir = ../../pages;

  mkSiteRoot =
    dir:
    pkgs.runCommand "site-${dir}" { } ''
      mkdir -p $out
      ln -s ${pagesDir}/${dir}/* $out/
      ln -s ${pagesDir}/shared $out/shared
    '';

  customErrors = ''
    handle_errors {
      root * ${mkSiteRoot "http"}
      rewrite * /error.html
      templates
      file_server
    }
  '';

  mkPermRedirect =
    {
      secure ? true,
      targetDomain,
      status ? "308",
      extraHandles ? "",
    }:
    {
      extraConfig = ''
        ${extraHandles}

        handle {
          redir http${lib.optionalString secure "s"}://${targetDomain}.srv{uri} ${status}
        }
      '';
    };

  mkTempRedirect =
    {
      secure ? true,
      domain,
      status ? "307",
      disableCache ? true,
      extraHandles ? "",
      preserveURI ? true,
    }:
    {
      extraConfig = ''
        ${extraHandles}

        handle {
          ${lib.optionalString disableCache ''header Cache-Control "no-store, no-cache, must-revalidate"''}
          redir http${lib.optionalString secure "s"}://${domain}.srv${lib.optionalString preserveURI "{uri}"} ${status}
        }
      '';
    };

  # upstreamErrors is a list of errors to intercept and use the core status pages instead of the container's given ones
  mkInternalProxy =
    {
      containerID,
      port ? 80,
      upstreamErrors ? [ ],
      extraHandles ? "",
    }:
    {
      extraConfig =
        let
          upstreamErrorBlock = lib.optionalString (upstreamErrors != [ ]) ''
            {
              @upstream_error status ${lib.concatMapStringsSep " " toString upstreamErrors}
              handle_response @upstream_error {
                error {rp.status_code}
              }
            }
          '';
        in
        ''
          ${extraHandles}

          handle {
            reverse_proxy 10.${hostNetStr}.${toString containerID}.2:${toString port} ${upstreamErrorBlock}
          }

          ${customErrors}
        '';
    };

  mkCorePage =
    {
      domain,
      dir ? domain,
      hosts ? [ "${domain}.srv" ],
      enableW3Redirect ? true,
      enableTemplates ? true,
      extraHandles ? "",
    }:
    let
      vhostConfig.extraConfig = ''
        ${extraHandles}

        handle /shared/partials/* {
          error 404
        }

        handle {
          root * ${mkSiteRoot dir}
          ${lib.optionalString enableTemplates "templates"}
          file_server
        }

        ${customErrors}
      '';

      mainVHosts = lib.genAttrs hosts (_: vhostConfig);
      w3VHost = lib.optionalAttrs enableW3Redirect {
        "www.${domain}.srv" = mkPermRedirect { targetDomain = domain; };
      };
    in
    mainVHosts // w3VHost;

  corePages = {
    # onboarding page
    cert = {
      # offer https as well for clients that already trust the root CA
      hosts = [
        "http://cert.srv"
        "https://cert.srv"
      ];
      extraHandles = ''
        handle /srv-root-ca.crt {
          header Content-Type "application/x-x509-ca-cert"
          header Content-Disposition "attachment; filename=\"srv-root-ca.crt\""
          root * ${dirOf certs.root.path}
          file_server
        }
      '';
    };

    # certificate authority overview page
    ca = {
      extraHandles = ''
        handle /stats.json {
          header Content-Type "application/json"
          header Cache-Control "no-store, no-cache, must-revalidate"
          root * /var/lib/ca-stats
          file_server
        }
      '';
    };

    # network directory page
    directory = {
      extraHandles = ''
        handle /services.json {
          header Content-Type "application/json"
          header Cache-Control "no-store, no-cache, must-revalidate"
          root * ${dirOf directoryJson}
          rewrite * /${baseNameOf directoryJson}
          file_server
        }
      '';
    };
  };

  corePageVHosts = lib.concatMapAttrs (name: args: mkCorePage ({ domain = name; } // args)) corePages;

  containerVHosts = lib.foldl' (
    acc: c:
    let
      baseDomain = c.networking.serve.domain;
      commonArgs = {
        containerID = c.networking.id;
        upstreamErrors = c.networking.serve.upstreamErrors;
      };

      mainVHost = {
        "${baseDomain}.srv" = mkInternalProxy (commonArgs // { port = c.networking.serve.port; });
      };

      w3VHost = lib.optionalAttrs c.networking.serve.enableW3Redirect {
        "www.${baseDomain}.srv" = mkPermRedirect { targetDomain = baseDomain; };
      };

      subVHosts = lib.mapAttrs' (
        sub: subCfg:
        lib.nameValuePair "${sub}.${baseDomain}.srv" (
          mkInternalProxy (commonArgs // { port = subCfg.port; })
        )
      ) c.networking.serve.subdomains;
    in
    acc // mainVHost // w3VHost // subVHosts
  ) { } localExternalContainers;

  directoryJson = pkgs.writeText "services.json" (
    builtins.toJSON config.dro1dSystems.containerMeta.collectedDirectoryInfo
  );
in
{
  # set SSOT for restricted domains
  dro1dSystems.networking.coreDomains = lib.attrNames corePages;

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

    virtualHosts =
      containerVHosts
      // corePageVHosts
      // {
        # handle insecure ACME CRL and then redirect http
        "http://ca.srv" = mkTempRedirect {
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
      };
  };

  systemd.services.caddy = {
    after = [
      "systemd-networkd.service"
      "network-online.target"
    ];
    wants = [
      "systemd-networkd.service"
      "network-online.target"
    ];
  };
}
