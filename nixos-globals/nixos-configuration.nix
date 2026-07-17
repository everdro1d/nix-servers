{ self, lib, pkgs, hostName, ... }:

{
  boot = {
    tmp.cleanOnBoot = true;

    loader = {
      grub = { # may not use grub but these should be defaults
        configurationLimit = 30;
      };
    };
  };

  networking = {
    hostName = "${hostName}";
    enableIPv6 = true;
    nftables.enable = true;

    networkmanager = {
      enable = true;
      insertNameservers = [
        "9.9.9.9"
        "149.112.112.112"
        "2620:fe::fe"
        "2620:fe::9"
      ];
    };

    firewall = {
      enable = true;
      allowPing = false;

      allowedTCPPorts = [];
      allowedTCPPortRanges = [];

      allowedUDPPorts = [];
      allowedUDPPortRanges = [];
    };
  };


  users.users.everdro1d = {
    isNormalUser = true;
    description = "everdro1d";
    extraGroups = [ "networkmanager" "wheel" ];
    packages = with pkgs; [];
  };

  nixpkgs = {
    config = {
      allowUnfree = true;
      permittedInsecurePackages = [];
      allowUnfreePredicate = pkg: builtins.elem (lib.getName pkg) [];
    };
  };

}
