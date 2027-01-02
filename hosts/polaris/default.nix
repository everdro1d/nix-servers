{
  inputs,
  config,
  pkgs,
  ...
}:
let
  inherit (inputs.nix-secrets.private) identity;
  inherit (config.security.nix-secrets) secrets;
in
{

  imports = [
    ./networking.nix
  ];

  dro1dSystems = {

    system = {
      users.users = {
        ${identity.online.username} = {
          identity = {
            name = identity.online.fullName;
            email = identity.online.email;
            pubKeys = identity.online.pubKeys;
          };
          trusted = true;
          hashedPasswordFile = secrets."users/${identity.online.username}/password".path;
        };
      };

      bootloader.grub.enable = true;
    };

    # replace these with profiles later (mostly)
    applications = {
      neovim.enable = true;
    };

    tools = {
      tmux.enable = false;
      git.enable = true;

      fzf.enable = true;
      bat.enable = true;

      bandwhich.enable = true;
    };

    packages = {
      htop.enable = true;
    };

    services = {
      ssh.enable = true;

      mounting = {
        enable = true;
        tui.enable = true;
      };
    };

    system.shells.enable = true;

  };

  # --- PKGS ---
  environment.systemPackages = with pkgs; [ ];

  system.stateVersion = "27.05";
}
