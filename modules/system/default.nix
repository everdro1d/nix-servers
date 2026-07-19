{ ... }:
{
  imports = [
    ./bootloader

    ./home-manager.nix
    ./nix.nix

    ./shells.nix
    ./users.nix
    ./services.nix

    ./misc.nix
  ];

  options.dro1dSystems.users = {};
}
