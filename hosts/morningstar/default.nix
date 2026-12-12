##
# MORNINGSTAR
# Model: Lenovo P14s Gen 4 AMD
##
{
  config,
  lib,
  pkgs,
  utils,
  ...
}:
{
  imports = [
    ./hardware-configuration.nix
    ../../modules/gui6.nix
    ../../modules/devmachine
  ];

  nix.settings.system-features = [
    "nixos-test"
    "benchmark"
    "big-parallel"
    "kvm"
    "gccarch-znver4"
    "gcctune-znver4"
  ];

  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;

  boot.kernelParams = [
    "mitigations=off"
  ];

  boot.initrd.kernelModules = [ "amdgpu" ];

  ##
  # Really feeling screwed by both NixOS and OpenZFS here.
  ##
  boot.zfs.package = pkgs.zfs_2_4;
  boot.kernelPackages = pkgs.linuxPackages_6_18;

  boot.extraModprobeConfig = ''
    options zfs zfs_arc_max=2147483648
  '';

  settings.sops.enable = true;

  security.tpm2.enable = true;
  security.tpm2.pkcs11.enable = true;
  security.tpm2.tctiEnvironment.enable = true;

  services.acpid = {
    enable = true;
    # logEvents = true;

    handlers.syncthing = lib.mkIf config.services.syncthing.enable {
      event = "ac_adapter.*";
      action = ''
        vals=($1)
        case ''${vals[3]} in
            00000000)
                ${pkgs.systemd}/bin/systemctl stop syncthing
                ;;
            00000001)
                ${pkgs.systemd}/bin/systemctl start syncthing
                ;;
        esac
      '';
    };
  };

  hardware.bluetooth.enable = true;

  hardware.sane.enable = true;
  hardware.sane.extraBackends = [
    pkgs.epsonscan2-v850
  ];
  services.udev.packages = [
    pkgs.epsonscan2-v850
  ];

  services.printing.enable = true;
  services.avahi.enable = true;
  services.avahi.nssmdns4 = true;
  programs.kdeconnect.enable = true;

  services.hardware.bolt.enable = true;

  networking.hostName = "MORNINGSTAR";
  networking.hostId = "ac94b74f";

  networking.firewall.allowedTCPPorts = [
    80
    443
    8080
  ];

  networking.modemmanager.enable = true;

  networking.extraHosts = ''
    127.0.1.1 morningstar.vs49688.net
  '';

  fileSystems."/" = {
    options = [
      "defaults"
      "size=25%"
      "mode=755"
    ];
  };

  fileSystems."/nix" = {
    neededForBoot = true;
    options = [
      "noatime"
      "nodiratime"
      "xattr"
      "posixacl"
    ];
  };

  fileSystems."/data" = {
    neededForBoot = true;
    options = [
      "noatime"
      "nodiratime"
      "xattr"
      "posixacl"
    ];
  };

  boot.zfs.requestEncryptionCredentials = [ "morningstar/private" ];
  boot.zfs.forceImportAll = true; # Only adds the -f flag to "zpool import", doesn't import ALL pools.

  users.mutableUsers = false;
  users.users.root.hashedPasswordFile = "/data/passwords/root";

  users.users.${config.settings.primaryUser.username} = {
    hashedPasswordFile = "/data/passwords/${config.settings.primaryUser.username}";
    packages = with pkgs; [
      luanti
      anki
      solar2
      supermeatboy
      (croc-lotg.override {
        version = "1.5.7";
        allowSubstitutes = true;
      })
      helltaker
      # xash3d-fwgs-full
    ];

    extraGroups = [ "tss" ];
  };

  i18n.supportedLocales = [
    "C.UTF-8/UTF-8"
    "en_US.UTF-8/UTF-8"
    "${config.i18n.defaultLocale}/UTF-8"
    "ru_RU.UTF-8/UTF-8"
    "ja_JP.UTF-8/UTF-8"
  ];

  systemd.tmpfiles.rules = [
    "L /usr/lib/locale/locale-archive - - - - /run/current-system/sw/lib/locale/locale-archive"
  ];

  # programs.quark-goldleaf.enable = true;

  programs.steam.enable = true;

  services.syncthing.enable = true;

  services.pipewire.wireplumber.extraConfig."10-disable-camera" = {
    "wireplumber.profiles" = {
      main = {
        "monitor.libcamera" = "disabled";
      };
    };
  };

  services.xserver.videoDrivers = [ "amdgpu" ];

  services.thermald.enable = true;

  system.stateVersion = "22.05";

  services.postgresql.enable = true;
  services.postgresql.package = pkgs.postgresql_18;

  systemd.services.set-battery-threshold = {
    description = "set battery charge threshold";

    confinement.enable = true;
    confinement.mode = "full-apivfs";
    confinement.binSh = null;

    after = [ "multi-user.target" ];

    unitConfig.ConditionPathExists = "/sys/class/power_supply/BAT0/charge_control_end_threshold";

    serviceConfig.ExecStart =
      let
        args = [
          "-c"
          "echo 80 > /sys/class/power_supply/BAT0/charge_control_end_threshold"
        ];
      in
      ''
        ${pkgs.bash}/bin/sh ${utils.escapeSystemdExecArgs args}
      '';

    serviceConfig.Type = "oneshot";
    serviceConfig.User = "root";
    serviceConfig.Group = "root";
    serviceConfig.RemainAfterExit = true;
    serviceConfig.BindPaths = [ "/sys/class/power_supply/BAT0" ];
  };

  environment.systemPackages = with pkgs; [
    gzdoom
    scummvm
    modem-manager-gui
  ];

  home-manager.users.${config.settings.primaryUser.username}.qt.kde.desktops = {
    "642bab9c-2c9e-46ab-a7bb-a313d0b5bd8a" = {
      sortOrder = 1;
    };
    "0718986c-d656-497c-b391-94fb01b582a3" = {
      sortOrder = 2;
    };
    "48f7abfb-0cdc-4555-b9bf-bc315edcde4b" = {
      sortOrder = 3;
    };
    "bf8eecb3-3423-4daa-840c-35a1e4f2f53a" = {
      sortOrder = 4;
    };
    "a74fb132-e80a-43b2-b628-ac0ed86304cf" = {
      sortOrder = 5;
    };
    "e8b7b8a7-8531-4aaa-b198-35418c07b960" = {
      sortOrder = 6;
    };
  };

  # virtualisation.waydroid.enable = true;

  environment.persistence."/data" = {
    enable = true;
    directories = [
      {
        directory = "/var/lib/postgresql";
        mode = "0750";
      }
      {
        directory = "/var/lib/waydroid";
        mode = "0755";
      }
    ];
  };
}
