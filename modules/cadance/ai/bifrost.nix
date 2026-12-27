{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.cadance.ai;
  bifrost = config.services.bifrost;
  postgresql = config.services.postgresql;
in
{
  options.cadance.ai.bifrostEnvironmentFile = lib.mkOption {
    type = lib.types.str;
  };

  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion = bifrost.host == "127.0.0.1" && !bifrost.openFirewall;
        message = "CADANCE's Bifrost gateway must listen on loopback with the firewall closed.";
      }
    ];

    services.bifrost = {
      enable = true;
      host = "127.0.0.1";
      port = 8080;
      environmentFile = cfg.bifrostEnvironmentFile;
      environment = {
        HOME = bifrost.stateDir;
        SSL_CERT_FILE = "${pkgs.cacert}/etc/ssl/certs/ca-bundle.crt";
      };
      settings =
        (import ./bifrost-config.nix {
          inherit lib cfg;
        })
        // {
          config_store = {
            enabled = true;
            type = "postgres";
            config = {
              host = "/run/postgresql";
              port = toString postgresql.settings.port;
              user = "bifrost";
              db_name = "bifrost";
              ssl_mode = "disable";
              # The driver requires this field even for Unix-socket peer authentication.
              password = "";
            };
          };
        };
    };

    services.postgresql = {
      ensureDatabases = [ "bifrost" ];
      ensureUsers = [
        {
          name = "bifrost";
          ensureDBOwnership = true;
        }
      ];
      authentication = lib.mkBefore ''
        local bifrost bifrost peer
        local all     bifrost reject
      '';
    };

    # DynamicUser reuses this account so PostgreSQL can authenticate its UID.
    users.users.bifrost = {
      isSystemUser = true;
      group = "bifrost";
    };
    users.groups.bifrost = { };

    environment.persistence."/data".directories = [
      {
        directory = "/var/lib/private/bifrost";
        mode = "0700";
      }
    ];

    systemd.services.bifrost = {
      requires = [ "postgresql.target" ];
      after = [ "postgresql.target" ];

      confinement = {
        enable = true;
        mode = "full-apivfs";
        configureNetworking = true;
        packages = [
          pkgs.cacert
          # The upstream pre-start script runs install from the unit's PATH.
          pkgs.coreutils
        ];
      };

      serviceConfig = {
        User = "bifrost";
        Group = "bifrost";
        BindReadOnlyPaths = [ "/run/postgresql" ];
        StateDirectoryMode = "0700";
        NoNewPrivileges = true;
        ProtectSystem = "strict";
      };
    };
  };
}
