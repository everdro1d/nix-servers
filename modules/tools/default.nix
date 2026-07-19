{ ... }:
{
  imports = [
    ./bandwhich.nix
    ./bat.nix
    ./fzf.nix
    ./git.nix
    ./packages.nix
    ./tmux.nix
  ];

  options.dro1dSystems = {
    tools        = {};
    packages     = {};
  };
}
