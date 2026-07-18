{ config, lib, ... }:
let
  cfg = config.dro1dSystems.services.ssh;
  users = config.dro1dSystems.users;
in
{
  options.dro1dSystems.services.ssh = lib.mkOption {
    type = lib.types.submodule ({ ... }: {
      options = {
        enable = lib.mkEnableOption "Enable ssh.";

        allowGlobal = lib.mkOption {
          type = lib.types.bool;
          default = false;
          description = "Open firewall on port 22 for all connections. Either this or Tailscale must be enabled.";
        };

        startWhenNeeded = lib.mkOption {
          type = lib.types.bool;
          default = true;
          description = "Only activate the agent when it is called upon.";
        };

        whitelistedInterface = lib.mkOption {
          type = lib.types.nullOr lib.types.str;
          default = null;
          description = "Optionally define an interface to whitelist for connecting.";
        };

      };
    });
    default = {};
    description = "Configure ssh.";
  };

  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion = !(cfg.allowGlobal && cfg.whitelistedInterface != null);
        message = "SSH Module Error: Host '${config.networking.hostName}': 'allowGlobal' and 'whitelistedInterface' are mutually exclusive.";
      }
      {
        assertion = cfg.allowGlobal || config.services.tailscale.enable || (cfg.whitelistedInterface != null);
        message = "SSH Module Error: Host '${config.networking.hostName}' must have one of: 'allowGlobal' set as true, 'whitelistedInterface' set, or have Tailscale enabled; to configure firewall access.";
      }
    ];

    services.openssh = {
      enable = true;
      openFirewall = cfg.allowGlobal;

      # pair with programs.ssh.startAgent
      startWhenNeeded = cfg.startWhenNeeded;

      settings = {
        PasswordAuthentication = false;
        KbdInteractiveAuthentication = false;

        PermitRootLogin = "no";
        MaxAuthTries = 3;

        AllowAgentForwarding = "no";
        X11Forwarding = false;
      };
    };

    programs.ssh.startAgent = !cfg.startWhenNeeded;

    networking.firewall.interfaces = lib.optionalAttrs (config.services.tailscale.enable) {
      "${config.services.tailscale.interfaceName}".allowedTCPPorts = [ 22 ];
    } // lib.optionalAttrs (cfg.whitelistedInterface != null) {
      "${cfg.whitelistedInterface}".allowedTCPPorts = [ 22 ];
    };

    home-manager.users = lib.mapAttrs (username: u: {
      programs.ssh = {
        enable = true;

        # Global settings applied across all connections
        matchBlocks = {
          "*" = {
            identitiesOnly = true;

            extraOptions = {
              ControlMaster = "auto";
              ControlPath = "~/.ssh/sockets/%r@%h:%p";
              ControlPersist = "10m";

              AddKeysToAgent = "yes";
            };
          };
        };
      };
    }) users;
  };
}
