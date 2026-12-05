{ config, lib, ... }: let
  cfg = config.settings.sops;
in {
  options.settings.sops = with lib; mkOption {
    type = types.submodule {
      options = {
        enable = mkEnableOption "System-level SOPS secrets";

        hostKey = mkOption {
          type = types.str;
          default = let
            prefix = if config.environment.persistence."/data".enable then "/data" else "";
          in "${prefix}/var/lib/sops-nix/host.key";
          description = "Path to the host's SOPS decryption identity.";
        };

        hostSecretsFile = mkOption {
          type = types.path;
          default = ../hosts + "/${lib.toLower config.networking.hostName}/secrets.yaml";
          description = "Encrypted host-specific SOPS secrets file.";
        };
      };
    };
  };

  config = lib.mkIf cfg.enable {
    sops.age.generateKey = false;
    sops.age.keyFile = cfg.hostKey;
    sops.age.sshKeyPaths = [];
    sops.gnupg.sshKeyPaths = [];

    sops.defaultSopsFile = lib.mkDefault cfg.hostSecretsFile;
    sops.validateSopsFiles = lib.mkDefault true;

    sops.secrets."ssh/host/rsa" = {
      mode = "0400";
      restartUnits = [ "sshd.service" ];
    };

    sops.secrets."ssh/host/ed25519" = {
      mode = "0400";
      restartUnits = [ "sshd.service" ];
    };

    sops.secrets."ssh/host/mldsa44-ed25519" = {
      mode = "0400";
      restartUnits = [ "sshd.service" ];
    };

    services.openssh.hostKeys = [
      {
        path = config.sops.secrets."ssh/host/rsa".path;
        type = "rsa";
      }
      # {
      #   path = config.sops.secrets."ssh/host/ed25519".path;
      #   type = "ed25519";
      # }
      {
        path = config.sops.secrets."ssh/host/mldsa44-ed25519".path;
        type = "mldsa44-ed25519";
      }
    ];

    environment.persistence."/data" = {
      directories = [
        { directory = "/var/lib/sops-nix"; mode = "0700"; }
      ];
    };
  };
}
