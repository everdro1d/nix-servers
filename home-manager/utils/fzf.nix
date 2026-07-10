{ ... }:
{
  programs.fzf = {
    enable = true;

    defaultOptions = [
      "--height=70%"
      "--layout=reverse"
      "--border"
      "--info inline"
    ];

    tmux = {
      enableShellIntegration = true;
    };

    fileWidgetOptions = [
      "--preview=\"test -f {} && bat {} || ls -lFaG --color=always {} | cut -d':' -f2 | cut -d' ' -f2\""
    ];

    changeDirWidgetOptions = [
      "--preview=\"test -d {} && ls -lFaG --color=always {} | cut -d':' -f2 | cut -d' ' -f2\" || bat {}"
    ];
  };
}
