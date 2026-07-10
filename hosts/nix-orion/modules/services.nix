{ ... }:
{
  services = {
    # set host specific options
    tailscale = {
      useRoutingFeatures = "server";
    };
  };
}
