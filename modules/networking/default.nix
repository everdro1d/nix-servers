{ ... }:
{
  imports = [
    ./cert-authority.nix
    ./containers.nix
    ./dns.nix
    ./networking.nix
    ./firewall.nix
    ./reverse-proxy.nix
  ];
}
