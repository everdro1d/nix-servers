{ config, ... }:
let
  cfg = config.dro1dSystems.containers.test;
in {
  dro1dSystems.containers.test = {
    enable = true;
    host = "polaris";
    networking = {
      id = 99;
      outboundAccess = "none";
      serve = {
        domain = "test";
        port = 8080;
        serviceDescription = "Lightweight python webserver for testing.";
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
              <title>test.srv</title>
              <h1>It works!</h1>
              <p>Served from container ID ${toString cfg.networking.id} over HTTPS.</p>
            ''
          } --port ${toString cfg.networking.serve.port}";
        };
      };
    };
  };
}
