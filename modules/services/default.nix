{
  imports = [
    ./mounting.nix
    ./ssh.nix
    ./tailscale.nix
  ];

  options.dro1dSystems.services = { };
}
