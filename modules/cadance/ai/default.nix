{
  lib,
  utils,
  config,
  pkgs,
  ...
}:
let
  cfg = config.cadance.ai;

  authCfg = config.cadance.auth.authelia;

  jsonFormat = pkgs.formats.json { };

  oidcRedirectUri = "https://${cfg.hostName}/oauth/oidc/callback";
  oidcScopes = [
    "openid"
    "profile"
    "email"
    "groups"
  ];
  oidcAuthCodeChallengeMethod = "S256";
in
{
  imports = [ ./bifrost.nix ];

  options.cadance.ai = with lib; {
    enable = mkEnableOption "Enable CADANCE AI";

    enableOpenWebUI = mkEnableOption "the Open WebUI service";

    hostName = mkOption {
      type = types.str;
      example = "chat.example.com";
    };

    enableOpenAIModels = mkOption {
      type = types.bool;
    };

    enableAnthropicModels = mkOption {
      type = types.bool;
    };

    enableXAIModels = mkOption {
      type = types.bool;
    };

    enableDeepSeekModels = mkOption {
      type = types.bool;
    };

    openWebUIEnvironmentFile = mkOption {
      type = types.str;
    };

    oauthClientId = mkOption {
      type = types.str;
      example = "00000000-0000-0000-0000-000000000000";
    };

    oauthProviderUrl = mkOption {
      type = types.str;
      example = "https://auth.example.com/.well-known/openid-configuration";
    };

    oauthProviderName = mkOption {
      type = types.str;
      example = "auth.example.com";
    };

    audioCpp = mkOption {
      type = types.submodule {
        options = {
          port = mkOption {
            default = 8881;
            type = with types; ints.between 1 65536;
          };

          models = mkOption {
            default = [ ];
            type = types.listOf types.attrs;
          };

          uiManagement = mkEnableOption "model management in the loopback audio.cpp UI";

          config = mkOption {
            readOnly = true;
            default = {
              lazy_load = true;
              log_request_body = false;
              max_request_body_bytes = 2147483648;

              models = cfg.audioCpp.models;
              models_root = "/var/lib/audiocpp/models";
            }
            // lib.optionalAttrs cfg.audioCpp.uiManagement {
              ui_management = true;
            };
            type = types.attrs;
          };

          configJSON = mkOption {
            readOnly = true;
            type = types.package;
            default = jsonFormat.generate "config.json" cfg.audioCpp.config;
          };
        };
      };
    };
  };

  config = lib.mkIf cfg.enable {
    services.postgresql.ensureDatabases = [ "open-webui" ];
    services.postgresql.ensureUsers = [
      {
        name = "open-webui";
        ensureDBOwnership = true;
      }
    ];

    services.open-webui = {
      enable = cfg.enableOpenWebUI;
      host = "127.0.0.1";
      port = 8090;

      package = lib.mkIf cfg.enableOpenWebUI (import ./open-webui-package.nix { inherit pkgs; });

      environmentFile = cfg.openWebUIEnvironmentFile;

      environment = {
        ANONYMIZED_TELEMETRY = "False";
        DO_NOT_TRACK = "True";
        SCARF_NO_ANALYTICS = "True";
        WEBUI_URL = "https://${cfg.hostName}";
        ENABLE_REALTIME_CHAT_SAVE = "True";
        ENABLE_VERSION_UPDATE_CHECK = "False";

        DATABASE_TYPE = "postgresql";
        DATABASE_USER = "open-webui";
        DATABASE_NAME = "open-webui";
        DATABASE_HOST = "127.0.0.1";
        DATABASE_PORT = "${toString config.services.postgresql.settings.port}";

        ENABLE_LOGIN_FORM = "False";
        ENABLE_OAUTH_SIGNUP = "True";
        ENABLE_OAUTH_PERSISTENT_CONFIG = "False";
        OAUTH_MERGE_ACCOUNTS_BY_EMAIL = "True";
        OAUTH_UPDATE_PICTURE_ON_LOGIN = "True";
        ENABLE_OAUTH_ID_TOKEN_COOKIE = "False";

        ENABLE_OAUTH_ROLE_MANAGEMENT = "True";
        OAUTH_ALLOWED_ROLES = "Open WebUI Users,Open WebUI Admins";
        OAUTH_ADMIN_ROLES = "Open WebUI Admins";
        OAUTH_ROLES_CLAIM = "groups";
        OAUTH_CODE_CHALLENGE_METHOD = oidcAuthCodeChallengeMethod;

        OAUTH_CLIENT_ID = cfg.oauthClientId;
        OPENID_PROVIDER_URL = cfg.oauthProviderUrl;
        OAUTH_PROVIDER_NAME = cfg.oauthProviderName;
        OAUTH_SCOPES = builtins.concatStringsSep " " oidcScopes;
        OPENID_REDIRECT_URI = oidcRedirectUri;
      };
    };

    cadance.ai.audioCpp.models = lib.mkBefore (import ./audio-cpp-models.nix { inherit lib pkgs; });

    systemd.services.audio-cpp = {
      description = "audio.cpp speech server";
      wantedBy = [ "multi-user.target" ];
      after = [ "network.target" ];

      # Kokoro's phonemizer reads these at runtime.
      environment = {
        AUDIOCPP_ESPEAK_LIBRARY = "${lib.getLib pkgs.espeak-ng}/lib/libespeak-ng.so.1";
        AUDIOCPP_ESPEAK_DATA = "${pkgs.espeak-ng}/share/espeak-ng-data";
      };

      # confinement.enable = true; # Fucks with DeviceAllow=

      path = with pkgs; [
        audio-cpp
      ];

      serviceConfig = {
        ExecStart =
          let
            args = [
              "--host"
              "127.0.0.1"
              "--port"
              (toString cfg.audioCpp.port)
              "--ui"
              "--backend"
              "vulkan"
              "--config"
              (toString cfg.audioCpp.configJSON)
              "--voice-dir"
              "/var/lib/audiocpp/voices"
            ];
          in
          [
            "${pkgs.audio-cpp}/bin/audiocpp_server ${utils.escapeSystemdExecArgs args}"
          ];

        StateDirectory = [
          "audiocpp"
        ];

        # Identity
        DynamicUser = true;

        # Privilege hardening
        NoNewPrivileges = true;
        PrivateTmp = true;
        PrivateUsers = true;
        ProtectSystem = "strict";
        ProtectHome = true;
        ProtectKernelTunables = true;
        ProtectKernelModules = true;
        ProtectKernelLogs = true;
        ProtectControlGroups = true;
        ProtectClock = true;
        ProtectHostname = true;
        ProtectProc = "invisible";
        ProcSubset = "pid";
        RestrictNamespaces = true;
        RestrictRealtime = true;
        RestrictSUIDSGID = true;
        LockPersonality = true;
        MemoryDenyWriteExecute = false; # Vulkan shader JIT
        RemoveIPC = true;

        # Filesystem
        PrivateDevices = false;
        DeviceAllow = [
          "/dev/dri/card0 rw"
          "/dev/dri/renderD128 rw"
        ];

        # Network
        RestrictAddressFamilies = [
          "AF_INET"
          "AF_UNIX"
        ];

        # Syscalls
        SystemCallArchitectures = "native";
        SystemCallFilter = [
          "@system-service"
          "@pkey"
          "~@privileged"
          "~@obsolete"
        ];

        CapabilityBoundingSet = "";
        AmbientCapabilities = "";
      };
    };

    services.caddy.virtualHosts."${cfg.hostName}".extraConfig = ''
      route {
        ${authCfg.caddyForwardAuthSnippet { }}
        encode zstd gzip
        ${
          if cfg.enableOpenWebUI then
            ''
              reverse_proxy http://${config.services.open-webui.host}:${toString config.services.open-webui.port}
            ''
          else
            ''
              respond "Open WebUI is temporarily unavailable for maintenance." 503
            ''
        }
      }
    '';

    cadance.auth.authelia.oidcProviders."${cfg.oauthClientId}" = {
      client_name = "Open WebUI";
      public = false;
      authorization_policy = "two_factor";
      require_pkce = true;
      pkce_challenge_method = oidcAuthCodeChallengeMethod;
      consent_mode = "implicit";
      redirect_uris = [ oidcRedirectUri ];
      scopes = oidcScopes;
      response_types = [ "code" ];
      grant_types = [ "authorization_code" ];
      access_token_signed_response_alg = "none";
      userinfo_signed_response_alg = "none";
      token_endpoint_auth_method = "client_secret_basic";
    };

    cadance.auth.authelia.accessRules."${cfg.hostName}" = [
      {
        policy = "two_factor";
        subject = [
          [ "group:SSO Users" ]
        ];
      }
      {
        policy = "deny";
      }
    ];
  };
}
