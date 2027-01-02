{
  inputs,
  config,
  lib,
  pkgs,
  ...
}:
let
  # TODO: replace with nix-secrets reference when on hardware
  intermediateKeyPath = "/var/lib/step-ca/secrets/srv-intermediate-ca.key";

  inherit (inputs.nix-secrets.private) certs;
  inherit (config.security.nix-secrets) secrets;
  inherit (config.dro1dSystems.networking) hostNet;
  hostNetStr = toString hostNet;
in
{
  security.pki.certificateFiles = [ certs.root.path ];

  dro1dSystems.system.users.services.step-ca = {
    description = "Step CA user.";
    # group defaults to name
    # home defaults to /var/lib/${name}
  };

  systemd.tmpfiles.rules = [
    "d /var/lib/step-ca 0750 step-ca step-ca -"
    "d /var/lib/step-ca/db 0700 step-ca step-ca -"
    "d /var/lib/step-ca/secrets 0700 step-ca step-ca -"

    "F /run/step-ca/password 0400 step-ca step-ca -"

    "d /var/lib/ca-stats 0755 root root -"
  ];

  services.step-ca = {
    enable = true;
    address = "10.${hostNetStr}.0.1";
    port = 8443;
    intermediatePasswordFile = "/run/step-ca/password";

    settings = {
      root = "${certs.root.path}";
      crt = "${certs.intermediate.path}";
      key = intermediateKeyPath;
      dnsNames = [
        "ca.srv"
        "10.${hostNetStr}.0.1"
      ];

      metricsAddress = "127.0.0.1:9100";

      db = {
        type = "badgerv2";
        dataSource = "/var/lib/step-ca/db";
      };

      # Automated CRL generation & updates
      crl = {
        enabled = true;
        generateOnRevoke = true;
        cacheDuration = "6h";
      };

      authority = {
        policy = {
          x509 = {
            # only explicitly allow defined domains
            allow.dns =
              config.dro1dSystems.networking.collectedCoreDomains # core domains and their www subdomains
              ++ config.dro1dSystems.containerMeta.allCollectedDomains; # list of all exposed container domains and subdomains (including www)

            allowWildcardNames = false;
          };
        };
        claims = {
          minTLSCertDuration = "5m";
          maxTLSCertDuration = "720h";
          defaultTLSCertDuration = "24h";
        };
        provisioners = [
          {
            type = "ACME";
            name = "acme";
          }
        ];
      };

      tls = {
        minVersion = 1.2;
        maxVersion = 1.3;
        renegotiation = false;
      };
    };
  };

  systemd = {
    services = {
      step-ca = {
        after = [
          "systemd-networkd.service"
          "network-online.target"
        ];
        wants = [
          "systemd-networkd.service"
          "network-online.target"
        ];
        serviceConfig = {
          DynamicUser = lib.mkForce false;
          User = "step-ca";
          Group = "step-ca";
        };
      };

      update-ca-stats = {
        description = "Scrape step-ca /metrics and CRL to generate stats.json";
        after = [
          "step-ca.service"
          "caddy.service"
        ];
        path = [ pkgs.openssl ];
        serviceConfig = {
          Type = "oneshot";
          ExecStart = "${pkgs.python3}/bin/python3 ${../../utils/ca-stats.py} ${certs.root.path}";
        };
      };
    };

    timers.update-ca-stats = {
      description = "Refresh Polaris CA stats.json every 2 minutes";
      wantedBy = [ "timers.target" ];
      timerConfig = {
        OnBootSec = "20s";
        OnUnitActiveSec = "2m";
        Unit = "update-ca-stats.service";
      };
    };
  };
}
