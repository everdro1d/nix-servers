{ lib, modulesPath, ... }:
{
  imports = [
    (modulesPath + "/profiles/qemu-guest.nix")
  ];

  # Placeholder root filesystem so NixOS evaluation succeeds;
  # build-vm overrides this automatically, and it'll replace this file
  # with `nixos-generate-config` once installed on real hardware.
  fileSystems."/" = {
    device = "/dev/disk/by-label/nixos";
    fsType = "ext4";
  };

  nixpkgs.hostPlatform = lib.mkDefault "x86_64-linux";
}
