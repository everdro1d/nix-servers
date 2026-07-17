{ config, lib, ... }:
let
  cfg = config.dro1dSystems.bootloader.grub;
in {
  options.dro1dSystems.bootloader.grub = {
    enable = lib.mkEnableOption "GRUB bootloader configuration";

    isEfi = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Whether the target system is EFI.";
    };

    device = lib.mkOption {
      type = lib.types.str;
      default = if cfg.isEfi then "nodev" else "/dev/sda";
      description = "The device where GRUB should be installed. For BIOS, specify the raw disk.";
    };

    timeout = lib.mkOption {
      type = lib.types.int;
      default = 10;
      description = "Boot menu timeout in seconds.";
    };

    defaultEntry = lib.mkOption {
      type = lib.types.either lib.types.int lib.types.str;
      default = "0";
      apply = builtins.toString;
      description = ''
        Index of the default menu item to be booted.
        Can also be set to "saved", which will make GRUB select
        the menu item that was used at the last boot.
      '';
    };

    useOSProber = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Whether to look for other operating systems.";
    };

    efiSysMountPoint = lib.mkOption {
      type = lib.types.str;
      default = "/boot";
      description = "The mount point of the EFI system partition (ignored in BIOS mode).";
    };
  };

  config = lib.mkIf cfg.enable {
    boot.loader = {
      systemd-boot.enable = false;
      timeout = cfg.timeout;

      efi = lib.mkIf (cfg.isEfi) {
        canTouchEfiVariables = true;
        efiSysMountPoint = cfg.efiSysMountPoint;
      };

      grub = {
        enable = true;
        device = cfg.device;
        useOSProber = cfg.useOSProber;
        efiSupport = cfg.isEfi;
        configurationLimit = 30;
        default = cfg.defaultEntry;
      };
    };
  };
}
