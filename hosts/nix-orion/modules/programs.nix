{ pkgs, ... }:
{
  programs = {
    localsend.enable = true;

    bash = {
      shellInit = ''
      '';

      shellAliases = {
        rebuild-flake = "sudo nixos-rebuild switch --flake $NIX_DOTFILES/#nix-orion";
      };
    };
  };
}
