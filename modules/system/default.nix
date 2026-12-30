{ ... }:
{
  imports = [
    ./bootloader


    ./home-manager.nix
    ./nix.nix

    ./shells.nix
    ./users.nix

    ./services.nix
    ./containers.nix

    ./misc.nix
  ];
}
