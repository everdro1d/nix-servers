{ pkgs, ... }:
{
  environment.systemPackages = with pkgs; [
    # basic util programs ---
    git
    git-filter-repo
    vim
    wget
    jq
    fzf
    bat
    zip
    unzip
    ripgrep

    # advanced utils & tools ---
    tmuxinator
    tailscale

    # tui tools ---
    htop
    bandwhich #network monitoring
    bashmount #mount ui

    # system utities ---
    home-manager

    # server utils

    # background tools ---
    acpi
  ];
}
