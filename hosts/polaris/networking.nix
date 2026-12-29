{ ... }:
{
  dro1dSystems = {
    services.tailscale = {
      enable = true;
      extraSetFlags = [
        "--advertise-routes=10.233.0.0/16"
      ];
      extraUpFlags = [
        "--advertise-tags=tag:server"
      ];
    };
  };
}
