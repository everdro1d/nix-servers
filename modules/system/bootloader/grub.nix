{ config, lib, ... }:
let
  inherit (lib)
    mkIf
    types
    mkOption
    mkEnableOption
    ;
  cfg = config.dro1dSystems.system.bootloader.grub;
in
{
  options.dro1dSystems.system.bootloader.grub = {
    enable = mkEnableOption "GRUB bootloader configuration";

    isEfi = mkOption {
      type = types.bool;
      default = true;
      description = "Whether the target system is EFI.";
    };

    devices = mkOption {
      type = with types; nullOr (listOf singleLineStr);
      default = null;
      example = [ "/dev/sda" ];
      description = "The device where GRUB should be installed. For BIOS, specify the raw disk.";
    };

    timeout = mkOption {
      type = types.int;
      default = 10;
      description = "Boot menu timeout in seconds.";
    };

    defaultEntry = mkOption {
      type = with types; either int str;
      default = "0";
      apply = toString;
      description = ''
        Index of the default menu item to be booted.
        Can also be set to "saved", which will make GRUB select
        the menu item that was used at the last boot.
      '';
    };

    useOSProber = mkOption {
      type = types.bool;
      default = false;
      description = "Whether to look for other operating systems.";
    };

    efiSysMountPoint = mkOption {
      type = types.str;
      default = "/boot";
      description = "The mount point of the EFI system partition (ignored in BIOS mode).";
    };
  };

  config = mkIf cfg.enable {
    boot.loader = {
      systemd-boot.enable = false;
      timeout = cfg.timeout;

      efi = mkIf (cfg.isEfi) {
        canTouchEfiVariables = true;
        efiSysMountPoint = cfg.efiSysMountPoint;
      };

      grub = {
        enable = true;
        devices =
          if cfg.devices != null then cfg.devices else (if cfg.isEfi then [ "nodev" ] else [ "/dev/sda" ]);
        useOSProber = cfg.useOSProber;
        efiSupport = cfg.isEfi;
        configurationLimit = 30;
        default = cfg.defaultEntry;
      };
    };
  };
}
