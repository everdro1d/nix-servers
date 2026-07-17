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
