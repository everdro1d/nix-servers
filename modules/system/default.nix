{ hostName, ... }:
{
  import = [
    ./bootloader

    ./home-manager.nix
    ./nix.nix

    ./users.nix
    ./services.nix
  ];

  boot.tmp.cleanOnBoot = true;

  environment = {
    sessionVariables = {
      rebuild-flake = "sudo nixos-rebuild switch --flake $FLAKE/#${hostName}";
    };

    variables = { };
  };

  time.timeZone = "UTC";

  i18n.defaultLocale = "en_US.UTF-8";

}
