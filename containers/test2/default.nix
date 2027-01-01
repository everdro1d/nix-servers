{ config, ... }:
let
  cfg = config.dro1dSystems.containers.test2;
in {
  dro1dSystems.containers.test2 = {
    enable = true;
    host = "polaris";
    networking = {
      id = 98;
      serve = {
        domain = "test2";
        port = 8080;
        serviceDescription = "Lightweight python webserver for testing with subdomain.";
        subdomains = { sub = 8090; };
      };
    };

    containerConfig = { pkgs, ... }: {
      system.stateVersion = "27.05";
      networking.firewall.allowedTCPPorts = [ cfg.networking.serve.port ];

      systemd.services.test-web = {
        wantedBy = [ "multi-user.target" ];
        after = [ "network.target" ];
        serviceConfig = {
          DynamicUser = true;
          ExecStart = "${pkgs.darkhttpd}/bin/darkhttpd ${
            pkgs.writeTextDir "index.html" ''
              <!doctype html>
              <title>test2.srv</title>
              <h1>It works!</h1>
              <p>Served from container ID ${toString cfg.networking.id} over HTTPS.</p>
            ''
          } --port ${toString cfg.networking.serve.port}";
        };
      };

      systemd.services.sub-test-web = {
        wantedBy = [ "multi-user.target" ];
        after = [ "network.target" ];
        serviceConfig = {
          DynamicUser = true;
          ExecStart = "${pkgs.darkhttpd}/bin/darkhttpd ${
            pkgs.writeTextDir "index.html" ''
              <!doctype html>
              <title>test2.srv</title>
              <h1>Subdomain works too!</h1>
              <p>Served from container ID ${toString cfg.networking.id} over HTTPS.</p>
            ''
          } --port ${toString cfg.networking.serve.subdomains.sub}";
        };
      };
    };
  };
}
