{ config, lib, pkgs, ... }:
# cmds (where hostName == polaris):
# - sudo nixos-rebuild build-vm --flake .#polaris
# - ./result/bin/run-polaris-vm
# - NIX_SSHOPTS="-p 2222 -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null" nixos-rebuild switch --flake .#polaris --target-host root@localhost --no-reexec

let
  hostKeyDir = "/var/lib/nix-secrets"; # e.g., "/dev/shm" or "/var/lib/nix-secrets"
  keyFileName = "identities.txt";      # Exact filename expected by identityPaths
  vmStagingDir = "/run/vm-host-key";
in
{
  virtualisation.vmVariant = {
    virtualisation = {
      memorySize = 2048; # RAM(MiB) - adjust higher if running heavy containers/databases
      cores = 2;

      sharedDirectories = {
        vm-host-key = {
          source = hostKeyDir;
          target = vmStagingDir;
        };
      };

      forwardPorts = [
        { from = "host"; host.port = 2222; guest.port = 22; }   # SSH: ssh -p 2222 user@localhost
        { from = "host"; host.port = 8080; guest.port = 80; }   # HTTP
        { from = "host"; host.port = 8443; guest.port = 443; }  # HTTPS
      ];
    };

    systemd.tmpfiles.rules = [
      "C /dev/shm/${keyFileName} 0400 root root - ${vmStagingDir}/${keyFileName}"
    ];

    services.getty.autologinUser = lib.mkForce "root";
    dro1dSystems.system.users = {
      root = {
        allowRemoteLogin = true;
        loginKeys = [
          "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAILj/xwy3FUhnu7VQjF6HQWu59fdaBmrTKzUn8WPgX9gG everdro1d@nixdesk"
        ];
      };
    };

    # Optional: Prevent server-specific firewall/Tailscale rules from blocking local QEMU port forwarding
    networking.firewall.allowedTCPPorts = [ 22 80 443 ];
  };
}

