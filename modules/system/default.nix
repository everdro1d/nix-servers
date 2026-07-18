{ hostName, ... }:
{
  import = [
    ./bootloader

    ./home-manager.nix
    ./nix.nix

    ./shells.nix
    ./users.nix
    ./services.nix
  ];

  # --- MISC ---

  time.timeZone = "UTC";

  i18n.defaultLocale = "en_US.UTF-8";

}
