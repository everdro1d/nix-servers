{ ... }:
{
  services = {
    xserver.xkb = {
      layout = "us";
      variant = "";
    };

    # usb
    devmon.enable = true;
    udisks2.enable = true;
  };
}
