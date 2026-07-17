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
      };
    };
  };
}
