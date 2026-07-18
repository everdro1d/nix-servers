{ self, config, lib, pkgs, ... }:
let
  inherit (lib) mkIf types mkOption mapAttrs mkEnableOption;
  cfg = config.dro1dSystems.tools.git;
  users = config.dro1dSystems.users.users;
in
{
  options.dro1dSystems.tools.git = mkOption {
    type = types.submodule ({ ... }: {
      options = {
        enable = mkEnableOption "Enable git.";

        defaultBranch = mkOption {
          type = types.str;
          default = "master";
        };

        defaultPullRebase = mkOption {
          type = types.bool;
          default = true;
        };

      };
    });
    default = {};
    description = "Configure git config.";
  };

  config = mkIf cfg.enable {
    environment.systemPackages = with pkgs; [
      git
      git-filter-repo

      writeScriptBin "git-dl" (builtins.readFile (self + /utils/git-dl.sh))
    ];

    programs.git = {
      enable = true;
      lfs.enable = true;
    };

    home-manager.users = mapAttrs (username: u: {
      programs.git = {
        enable = true;
        lfs.enable = true;

        settings = {
          user = {
            name = u.identity.username;
            email = u.identity.email;
          };

          init.defaultBranch = cfg.defaultBranch;
          push.autoSetupRemote = true;
          pull.rebase = cfg.defaultPullRebase;

          core.sshCommand = "ssh -i ~/.ssh/id_ed25519";

          alias = {
            br = "branch";
            co = "checkout";
            st = "status";
            ls = "log --pretty=format:\"%C(yellow)%h%Cred%d\\\\ %Creset%s%Cblue\\\\ [%cn]\" --decorate";
            ll = "log --pretty=format:\"%C(yellow)%h%Cred%d\\\\ %Creset%s%Cblue\\\\ [%cn]\" --decorate --numstat";
            lg = "log --color --graph --pretty=format:'%Cred%h%Creset -%C(yellow)%d%Creset %s %Cgreen(%cr) %C(bold blue)<%an>%Creset' --abbrev-commit";
            cm = "commit -m";
            ca = "commit -am";
            dc = "diff --cached";
            amend = "commit --amend -m";

            # aliases for submodule
            update = "submodule update --init --recursive";
            foreach = "submodule foreach";
          };
        };


        ignores = [
          ".classpath"
          ".env"
          ".flattened-pom.xml"
          ".gradle/"
          ".idea/"
          "*.iml"
          "*.settings"
          "*.tgz"
          "tmux-*.log"
          "bin/"
          "build/"
          "out/"
          "result/"
          "**/.DS_Store"
        ];
      };
    }) users;
  };
}
