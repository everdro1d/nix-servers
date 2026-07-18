{ hostName, ... }:
{
  import = [
    ./bootloader

    ./home-manager.nix
    ./nix.nix

    ./users.nix
    ./services.nix
  ];

  # --- MISC ---

  environment = {
    sessionVariables = { };
    variables = { };
  };

  time.timeZone = "UTC";

  i18n.defaultLocale = "en_US.UTF-8";

}
