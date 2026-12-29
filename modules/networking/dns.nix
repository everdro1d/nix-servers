{ ... }:
{
  services.coredns = {
    enable = true;
    config = ''
      srv:53 {
        bind 10.233.0.1
        template IN A {
          match .*\.srv\.$
          answer "{{ .Name }} 60 IN A 10.233.0.1"
        }
        log
        errors
      }
    '';
  };

  boot.kernel.sysctl."net.ipv4.ip_nonlocal_bind" = 1;

  systemd.services.coredns = {
    after = [ "systemd-networkd.service" "network-online.target" ];
    wants = [ "systemd-networkd.service" "network-online.target" ];
  };
}
