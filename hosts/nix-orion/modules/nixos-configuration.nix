{ self, inputs, pkgs, lib, ... }:
{
  boot.loader = {
    # ensure disabled (may have to clean up oldfiles on fresh install)
    systemd-boot.enable = false;

    timeout = 10;
    efi = {
      canTouchEfiVariables = true;
      efiSysMountPoint = "/boot";
    };
    grub = {
      enable = true;
      device = "nodev";
      useOSProber = true;
      efiSupport = true;
    };
  };

  users.users.everdro1d = {
    extraGroups = []; # merges with base
  };

  nixpkgs = {
    config = {
      allowUnfreePredicate = pkg: builtins.elem (lib.getName pkg) [ ];
    };
  };

  environment = {
    sessionVariables = {
      # machine specific session vars here
    };
    variables = {
      # machine specific vars here
    };
  };

  system.stateVersion = "26.05";
}
