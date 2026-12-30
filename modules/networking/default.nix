{ ... }:
{
  imports = [
    ./cert-authority.nix
    ./dns.nix
    ./networking.nix
    ./firewall.nix
    ./reverse-proxy.nix
  ];
}
