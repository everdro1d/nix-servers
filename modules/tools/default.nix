{ pkgs, ... }:
{
  import = [
    ./bandwhich.nix
    ./bat.nix
    ./fzf.nix
    ./git.nix
    ./tmux.nix
  ];

  environment.systemPackages = with pkgs; [
    htop
  ];
}
