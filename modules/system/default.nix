{
  import = [
    ./home-manager.nix

    ./users.nix
    ./services.nix
  ];

  environment = {
    sessionVariables = {
      NIX_DOTFILES = "$HOME/nix-dotfiles";
    };

    variables = { };
  };

  time.timeZone = "UTC";

  i18n.defaultLocale = "en_US.UTF-8";

  nix.settings.experimental-features = [ "nix-command" "flakes" ];
}
