{ config, lib, pkgs, ... }:
let
  cfg = config.dro1dSystems.environment.shells;
in
{
  options.dro1dSystems.environment.shells = {
    enable = lib.mkEnableOption "Enable default shell configurations.";

    defaultShell = lib.mkOption {
      type = lib.types.enum [ "bash" "zsh" "fish" ];
      default = "bash";
      description = "Set default shell for all users.";
    };

    historyControl = lib.mkOption {
      type = lib.types.str;
      default = "ignoreboth";
      description = "Value for Bash HISTCONTROL variable (e.g., ignorespace, ignoredups, ignoreboth).";
    };

    historySize = lib.mkOption {
      type = lib.types.int;
      default = 10000;
      description = "Number of history lines to retain.";
    };
  };

  config = lib.mkIf cfg.enable {

    users.defaultUserShell = pkgs."${cfg.defaultShell}";
    programs."${cfg.defaultShell}".enable = true;

    programs.bash = {
      enableCompletion = true;

      shellOpts = [
        "histappend"
        "checkwinsize"
        "globstar"
        "cdspell"
        "cmdhist"
      ];

      interactiveShellInit = ''
        export HISTCONTROL="${cfg.historyControl}"
        export HISTSIZE=${toString cfg.historySize}
        export HISTFILESIZE=${toString (cfg.historySize * 2)}

        bind '"\ee": edit-and-execute-command'
      '';
    };

    programs.zsh = {
      enableCompletion = true;

      setOptions = [
        "HIST_REDUCE_BLANKS"
        "HIST_EXPIRE_DUPS_FIRST"
        "SHARE_HISTORY"
        "AUTO_CD"
        "EXTENDED_GLOB"
      ] ++ lib.optionals (cfg.historyControl == "ignoreboth" || cfg.historyControl == "ignoredups") [ "HIST_IGNORE_DUPS" ]
        ++ lib.optionals (cfg.historyControl == "ignoreboth" || cfg.historyControl == "ignorespace") [ "HIST_IGNORE_SPACE" ];

      interactiveShellInit = ''
        export HISTSIZE=${toString cfg.historySize}
        export SAVEHIST=${toString (cfg.historySize * 2)}
        export KEYTIMEOUT=1

        autoload -Uz edit-command-line
        zle -N edit-command-line
        bindkey '\ee' edit-command-line
      '';
    };

    programs.fish = {
      interactiveShellInit = ''
        set -g fish_greeting ""
        fish_vi_key_bindings

        bind \ee edit_command_buffer
      '';
    };

    environment = {
      sessionVariables = {
        BLOCKSIZE = "human";
        LESS = "-R --mouse --wheel -F -X";
      };

      shellAliases = {
        ".."    = "cd ..";
        "..."   = "cd ../..";
        "l"     = "ls -lah";
        "la"    = "ls -A";
        "ll"    = "ls -l";
      };
    };
  };
}
