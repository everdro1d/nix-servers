{ pkgs, config, ... }:
{
  home.stateVersion = "26.05";

  home.shell.enableBashIntegration = true;

  imports = [
    ./home-programs.nix
    ./home-packages.nix
    ./home-files.nix

    ./systemd.nix
  ];
}
