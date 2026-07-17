{ lib, pkgs, ... }:
{
  programs = {
    git.enable = true;

    tmux.enable = true;

    bash = {
      interactiveShellInit = ''
        eval "$(fzf --bash)"

        export HISTCONTROL=ignoreboth
      '';

      shellAliases = {
        "ff" = "fzf --preview=\"test -f {} && bat {} || ls -lFaG --color=always {} | cut -d':' -f2 | cut -d' ' -f2\"";

        "t" = "tmux";
        "ta" = "tmux attach -t";
        "tk" = "tmux kill-session -t";
        "tls" = "tmux list-sessions";
        "mux" = "tmuxinator";
      };
    };

    ssh = {
      startAgent = lib.mkDefault true;
    };

    nh = {
      enable = true;
      clean = {
        enable = true;
        extraArgs = "--keep-since 4d --keep 3";
      };
      flake = "$NIX_DOTFILES"; # ensure set in host config
    };
  };
}
