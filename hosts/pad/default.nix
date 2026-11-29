#
#  Specific system configuration settings for server
#


{ pkgs, config, lib, unstable, inputs, vars, host, ... }:

{
  imports =
    [
      # Include the results of the hardware scan.
      ./hardware-configuration.nix
      ../configuration-desktop.nix
      ../../modules/desktops/virtualisation/docker.nix
    ];


  # Use the systemd-boot EFI boot loader.
  # Use the GRUB UEFI boot loader.
  boot.loader.systemd-boot.enable = false;
  boot.loader.efi = {
    canTouchEfiVariables = true;
    efiSysMountPoint = "/boot";
  };
  boot.loader.grub = {
    enable = true;
    efiSupport = true;
    device = "nodev";
    enableCryptodisk = true;
    useOSProber = true;
    configurationLimit = 20;
    default = 0;
  };
  boot.kernelParams = [
    "video=DSI-1:panel_orientation=right_side_up"
    "fbcon=rotate:1"
    "ignore_loglevel"
  ];

  boot.initrd.luks.devices."luks-c013d73a-37ec-4a8c-9eb9-55a489a50c93".device = "/dev/disk/by-uuid/c013d73a-37ec-4a8c-9eb9-55a489a50c93";

  # Enable Desktop Environment.
  gnome.enable = true;

  # smaller swap due to limited space
  swapDevices = lib.mkForce [{
    device = "/swapfile";
    size = 8 * 1024;
  }];
  hardware.sensor.iio.enable = true;
  systemd.services.iio-sensor-proxy.serviceConfig.ReadWritePaths = [
    "/sys/devices/pci0000:00/0000:00:17.1/i2c_designware.3/i2c-3/i2c-10EC5280:00/iio:device0/buffer"
  ];
  environment.systemPackages = with pkgs; [ xournalpp ];
}






