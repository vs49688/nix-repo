{ config, pkgs, lib, ... }:
{
  imports = [
    ./hardware-configuration.nix
    ../../modules/gui6.nix
  ];

  # Use the systemd-boot EFI boot loader.
  boot.loader.systemd-boot.enable = true;
  boot.loader.systemd-boot.configurationLimit = 1;
  boot.loader.efi.canTouchEfiVariables = true;

  settings.sops.enable = true;

  networking.hostName = "AVALON";
  networking.hostId   = "6661afde";

  networking.extraHosts = ''
    127.0.1.1 avalon.vs49688.net
  '';

  fileSystems."/" = {
    options       = [ "noatime" "nodiratime" "discard" ];
  };

  services.xserver.videoDrivers = [
    "nvidia"
  ];

  hardware.nvidia.package = config.boot.kernelPackages.nvidiaPackages.legacy_580;
  hardware.nvidia.modesetting.enable = true;
  hardware.graphics.enable32Bit = false;

  virtualisation.libvirtd.enable = false;

  services.fail2ban.enable = true;
  services.fail2ban.ignoreIP = [
    "192.168.0.0/22"
  ];

  services.smartd = {
    enable = true;

    devices = [
      ##
      # Root
      ##
      { device = "/dev/disk/by-id/ata-KINGSTON_SUV400S37120G_50026B776504C496"; }
    ];
  };

  services.printing.enable = true;

  services.avahi.enable = true;

  services.prometheus.exporters.node.enable = true;
  services.prometheus.exporters.node.openFirewall = true;

  services.syncthing.enable = true;

  system.stateVersion = "22.05";
}

