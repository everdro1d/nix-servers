{ config, lib, ... }:
with lib;
let
  cfg = config.dro1dSystems.containers;

  allContainers = attrValues cfg;
  externalContainers = filter (c: !c.networking.internalOnly) allContainers;
  allDomains = concatMap (c: c.networking.serve.collectedDomains) externalContainers;
in
{
  options.dro1dSystems = {
    containers = mkOption {
      type =
        with types;
        attrsOf (
          submodule (
            { name, config, ... }: {
              options.networking.serve = {
                subdomains = mkOption {
                  type =
                    with types;
                    attrsOf (submodule {
                      options = {

                        unlisted = mkOption {
                          type = types.bool;
                          default = false;
                          description = "Whether this subdomain should remain unlisted on the directory (i.e. container administration page, etc).";
                        };

                      };
                    });
                };

                humanName = mkOption {
                  type = types.str;
                  default = name;
                  description = "A human readable name suitable for display in the directory.";
                };

                serviceDescription = mkOption {
                  type = types.str;
                  default = name;
                  description = "Short service description as seen in the directory listing.";
                };

                unlisted = mkOption {
                  type = types.bool;
                  default = false;
                  description = "Whether the container's domains should remain unlisted on the directory (i.e. internal administration pages, etc).";
                };

                # read only
                collectedDomains = mkOption {
                  type = with types; listOf str;
                  readOnly = true;
                  description = "All FQDNs (main domain, optional www redirect, and subdomains) registered for this container.";
                };
              };

              # this container's config block for read only stuff
              config = {
                networking.serve.collectedDomains =
                  let
                    base = config.networking.serve.domain;
                    # main domain
                  in
                  [ "${base}.srv" ]
                  # www subdomain redirect
                  ++ lib.optional config.networking.serve.enableW3Redirect "www.${base}.srv"
                  # all other subdomains
                  ++ map (sub: "${sub}.${base}.srv") (lib.attrNames config.networking.serve.subdomains);
              };

            }
          )
        );
    };

    containerMeta = {
      allCollectedDomains = mkOption {
        type = with types; listOf str;
        readOnly = true;
        description = "All FQDNs (main domain, optional www redirect, and subdomains) registered.";
      };

      externalContainers = mkOption {
        type = with types; listOf attrs;
        readOnly = true;
        description = "Attr set of all external facing containers.";
      };

      localContainers = mkOption {
        type = types.attrs;
        readOnly = true;
        description = "All containers hosted on this machine.";
      };

      localExternalContainers = mkOption {
        type = with types; listOf attrs;
        readOnly = true;
        description = "All external facing containers hosted on this machine.";
      };

      sortedExternalContainers = mkOption {
        type = with types; listOf attrs;
        readOnly = true;
        description = "All external facing containers sorted alphabetically by domain.";
      };

      collectedDirectoryInfo = mkOption {
        type = with types; listOf attrs;
        readOnly = true;
        description = "Service directory metadata for all external containers, sorted alphabetically.";
      };
    };
  };

  # SSOT collections
  config = {
    dro1dSystems.containerMeta = {
      inherit externalContainers;

      localContainers = filterAttrs (_name: c: c.host == config.networking.hostName) cfg;

      localExternalContainers = filter (c: c.host == config.networking.hostName) externalContainers;

      sortedExternalContainers = sort (
        a: b: a.networking.serve.domain < b.networking.serve.domain
      ) externalContainers;

      allCollectedDomains = allDomains;

      collectedDirectoryInfo =
        map
          (c: {
            name = c.networking.serve.humanName;
            domain = "${c.networking.serve.domain}.srv";
            url = "https://${c.networking.serve.domain}.srv";
            description = c.networking.serve.serviceDescription;
            host = c.host;
            subdomains = map (sub: {
              name = sub;
              domain = "${sub}.${c.networking.serve.domain}.srv";
              url = "https://${sub}.${c.networking.serve.domain}.srv";
            }) (attrNames (filterAttrs (_sub: subCfg: !subCfg.unlisted) c.networking.serve.subdomains));
          })
          (
            filter (c: !c.networking.serve.unlisted) config.dro1dSystems.containerMeta.sortedExternalContainers
          );
    };
  };
}
