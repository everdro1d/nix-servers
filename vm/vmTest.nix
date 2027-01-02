{
  config,
  lib,
  pkgs,
  ...
}:
# cmds (where hostName == polaris):
# - sudo nixos-rebuild build-vm --flake .#polaris && ./result/bin/run-polaris-vm
{
  virtualisation.vmVariant = {
    virtualisation = {
      memorySize = 2048; # RAM(MiB) - adjust higher if running heavy containers/databases
      cores = 2;

      sharedDirectories = {
        nvim-config = {
          source = "/home/everdro1d/.config/nvim";
          target = "/root/.config/nvim";
        };
      };

      forwardPorts = [
        {
          from = "host";
          host.port = 2222;
          guest.port = 22;
        } # SSH: ssh -p 2222 user@localhost
        {
          from = "host";
          host.port = 8080;
          guest.port = 80;
        } # HTTP
        {
          from = "host";
          host.port = 8443;
          guest.port = 443;
        } # HTTPS
      ];
    };

    services.getty.autologinUser = lib.mkForce "root";

    users.mutableUsers = lib.mkForce true;
    dro1dSystems.system.users.users = {
      everdro1d = {
        allowRemoteLogin = true;
        loginKeys = [
          "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAILj/xwy3FUhnu7VQjF6HQWu59fdaBmrTKzUn8WPgX9gG everdro1d@nixdesk"
        ];
      };
    };

    # Optional: Prevent server-specific firewall/Tailscale rules from blocking local QEMU port forwarding
    networking.firewall.allowedTCPPorts = [
      22
      80
      443
    ];
  };
}
