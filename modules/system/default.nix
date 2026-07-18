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
      NIX_DOTFILES = "$HOME/nix-dotfiles";
      rebuild-flake = "sudo nixos-rebuild switch --flake $NIX_DOTFILES/#${hostName}";
    };

    variables = { };
  };

  time.timeZone = "UTC";

  i18n.defaultLocale = "en_US.UTF-8";

  nix.settings.experimental-features = [ "nix-command" "flakes" ];
}
