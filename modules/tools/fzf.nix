{ config, lib, pkgs, ... }:
let
  cfg = config.dro1dSystems.tools.fzf;
  users = config.dro1dSystems.users;

  useBat = if config.dro1dSystems.tools.bat.enable
           then "bat" else "cat";
in
{
  options.dro1dSystems.tools.fzf.enable = lib.mkEnableOption "Enable fzf.";

  config = lib.mkIf cfg.enable {
    environment = {
      systemPackages = with pkgs; [
        fzf
      ];

      shellAliases = {
        "ff" = "fzf --preview=\"test -f {} && ${useBat} {} || ls -lFaG --color=always {} | cut -d':' -f2 | cut -d' ' -f2\"";
      };
    };

    home-manager.users = lib.mapAttrs (username: u: {
      programs.fzf =
      let
        shell = if config.users.users.username.shell != null
                then config.users.users.username.shell
                else pkgs.bash;
      in {
        enable = true;

        defaultOptions = [
          "--height=70%"
          "--layout=reverse"
          "--border"
          "--info inline"
        ];

        tmux = lib.mkIf (config.dro1dSystems.tools.tmux.enable) {
          enableShellIntegration = true;
        };

        enableBashIntegration = shell == pkgs.bash;
        enableZshIntegration  = shell == pkgs.zsh;
        enableFishIntegration = shell == pkgs.fish;

        fileWidgetOptions = [
          "--preview=\"test -f {} && ${useBat} {} || ls -lFaG --color=always {} | cut -d':' -f2 | cut -d' ' -f2\""
        ];

        changeDirWidgetOptions = [
          "--preview=\"test -d {} && ls -lFaG --color=always {} | cut -d':' -f2 | cut -d' ' -f2\" || ${useBat} {}"
        ];
      };
    }) users;
  };
}
