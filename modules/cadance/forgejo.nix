{
  config,
  pkgs,
  lib,
  ...
}:
let
  cfg = config.cadance.forgejo;
  mcpPort = 8098;
  mcpIssuerPath = "/forgejo-mcp-issuer";
  mcpScope = "forgejo_mcp";
  authelia = config.cadance.auth.authelia;
  forgejoURL = "https://${cfg.hostName}";
  forgejoMcp = pkgs.forgejo-mcp.overrideAttrs (old: {
    patches = (old.patches or [ ]) ++ [ ./forgejo-mcp-48mib.patch ];
  });
in
{
  options.cadance.forgejo = with lib; {
    enable = mkEnableOption "Enable CADANCE Forgejo";

    appName = mkOption {
      type = types.str;
      example = "My Forgejo";
    };

    hostName = mkOption {
      type = types.str;
      example = "git.example.com";
    };

    noreplyEmail = mkOption {
      type = types.str;
      example = "noreply@example.com";
    };

    smtpAddress = mkOption {
      type = types.str;
      example = "smtp.example.com";
    };

    smtpUsername = mkOption {
      type = types.str;
      example = "noreply@example.com";
    };

    smtpPasswordFile = mkOption {
      type = types.str;
    };

    runnerTokenFile = mkOption {
      type = types.str;
    };

    oidcClientId = mkOption {
      type = types.str;
      example = "00000000-0000-0000-0000-000000000000";
    };

    mcpEnabled = mkOption {
      type = types.bool;
      default = false;
    };

    mcpOidcClientId = mkOption {
      type = types.str;
      example = "00000000-0000-0000-0000-000000000000";
    };

    mcpSigningKeyFile = mkOption {
      type = types.nullOr types.str;
      default = null;
      description = "PEM signing key file for the Forgejo MCP OAuth resource server.";
    };

    sshSigningKey = mkOption {
      type = types.submodule ({
        options = {
          publicKey = mkOption {
            type = types.str;
          };

          privateKeyFile = mkOption {
            type = types.str;
          };

          publicKeyFile = mkOption {
            readOnly = true;
            type = types.package;
            default = pkgs.writeText "signing_key.pub" cfg.sshSigningKey.publicKey;
          };
        };
      });
    };

    runnerUuid = mkOption {
      type = types.str;
      example = "c9e50be9-a7c3-4aee-ba35-624c4ff8c519";
      description = ''
        UUID the runner was registered under, as stored in its .runner file.
      '';
    };

    localNetworks = mkOption {
      type = types.listOf types.str;
      default = [ ];
    };
  };

  config = lib.mkIf cfg.enable {
    ##
    # Note that we use git@ instead for forgjo@ for SSH.
    ##
    users.groups.git.gid = 1001;
    users.users.git = {
      isNormalUser = true;
      group = "git";
      uid = 1001;
      home = "/var/lib/forgejo";
    };

    systemd.services.forgejo.serviceConfig.LoadCredential = [
      "signing_key:${cfg.sshSigningKey.privateKeyFile}"

      # Not a secret, but Forgejo needs them in the same folder.
      "signing_key.pub:${cfg.sshSigningKey.publicKeyFile}"
    ];

    services.forgejo = {
      enable = true;

      user = "git";
      group = "git";

      database.type = "postgres";
      database.user = "git";
      database.name = "forgejo";
      database.socket = "/run/postgresql";
      database.createDatabase = false;

      lfs.enable = true;

      package = pkgs.forgejo; # Not LTS

      secrets.mailer.PASSWD = cfg.smtpPasswordFile;

      settings = {
        DEFAULT.APP_NAME = cfg.appName;

        log = {
          LEVEL = "Info";
          LOGGER_ROUTER_MODE = "";
        };

        database = {
          LOG_SQL = false;
        };

        indexer = {
          ISSUE_INDEXER_TYPE = "db";
        };

        session = {
          PROVIDER = "db";
          COOKIE_SECURE = true;
          SESSION_LIFE_TIME = 1209600; # 2 weeks
          DOMAIN = cfg.hostName;
          SAME_SITE = "lax"; # Breaks OAuth2 external login if strict
        };

        server = {
          ROOT_URL = "https://${cfg.hostName}/";
          DOMAIN = cfg.hostName;
          PROTOCOL = "http+unix";
          DISABLE_SSH = false;
          SSH_PORT = 22;
          SSH_DOMAIN = "%(DOMAIN)s";

          OFFLINE_MODE = true;
          DISABLE_ROUTER_LOG = true;
          LANDING_PAGE = "explore";
        };

        security = {
          IMPORT_LOCAL_PATHS = false;
          LOGIN_REMEMBER_DAYS = 14;
          REVERSE_PROXY_TRUSTED_PROXIES = "127.0.0.0/8,::1/128";
        };

        cors = {
          ENABLED = true;
          SCHEME = "https";
          ALLOW_DOMAIN = cfg.hostName;
          ALLOW_SUBDOMAIN = false;
        };

        ##
        # Can't use system sendmail:
        # Work around https://github.com/NixOS/nixpkgs/issues/42117
        ##
        mailer = {
          ENABLED = true;
          PROTOCOL = "smtps";
          SMTP_ADDR = cfg.smtpAddress;
          SMTP_PORT = 465;
          HELO_HOSTNAME = cfg.hostName;
          USER = cfg.smtpUsername;

          SEND_AS_PLAIN_TEXT = true;
          FROM = "%(APP_NAME)s <${cfg.noreplyEmail}>";
          SUBJECT_PREFIX = "[%(APP_NAME)s]";
        };

        service = {
          REGISTER_EMAIL_CONFIRM = false;
          ENABLE_NOTIFY_MAIL = true;
          ENABLE_CAPTCHA = false;
          REQUIRE_SIGNIN_VIEW = false;
          DEFAULT_KEEP_EMAIL_PRIVATE = true;
          DISABLE_REGISTRATION = true;
        };

        picture = {
          DISABLE_GRAVATAR = true;
          ENABLE_FEDERATED_AVATAR = false;
        };

        openid = {
          ENABLE_OPENID_SIGNIN = false;
          ENABLE_OPENID_SIGNUP = false;
        };

        # CADANCE resolves the public Forgejo hostname to loopback.
        authorized_integration.ALLOWED_DOMAINS = lib.mkIf cfg.mcpEnabled cfg.hostName;

        oauth2_client = {
          USERNAME = "userid";
          ACCOUNT_LINKING = "auto";
        };

        attachment = {
          ENABLED = true;
          PATH = "${config.services.forgejo.stateDir}/data/attachments";
          ALLOWED_TYPES = "*/*";
          MAX_SIZE = 500;
          MAX_FILES = 5;
        };

        ui = {
          DEFAULT_THEME = "forgejo-dark";
        };

        "cron.repo_health_check" = {
          SCHEDULE = "@every 24h";
          TIMEOUT = "300s";
        };

        other = {
          SHOW_FOOTER_BRANDING = false;
          SHOW_FOOTER_VERSION = false;
          SHOW_FOOTER_TEMPLATE_LOAD_TIME = false;
        };

        repository = {
          DEFAULT_BRANCH = "master";
          ENABLE_PUSH_CREATE_USER = true;
          ENABLE_PUSH_CREATE_ORG = true;
        };

        "repository.signing" = {
          FORMAT = "ssh";
          SIGNING_KEY = "/run/credentials/forgejo.service/signing_key.pub";
          SIGNING_NAME = "%(APP_NAME)s";
          SIGNING_EMAIL = cfg.noreplyEmail;
        };

        "git.timeout" = {
          MIGRATE = 3600; # 1 hour
        };

        metrics = {
          ENABLED = true;
          ENABLE_ISSUE_BY_LABEL = true;
          ENABLE_ISSUE_BY_REPOSITORY_LABEL = true;
        };

        actions = {
          ENABLED = true;
          DEFAULT_ACTIONS_URL = "https://${cfg.hostName}";
        };
      };
    };
    systemd.services.forgejo.requires = lib.mkForce [ ];
    users.groups.git.members = [ config.services.caddy.group ];

    services.forgejo-runner.instances.CADANCE = {
      enable = true;

      settings = {
        runner = {
          capacity = 5;
          insecure = false;
          labels = [
            "debian-latest:docker://node:current"
            "ubuntu-latest:docker://node:current"
            "nixos:docker://${cfg.hostName}/oci/forgejo-ci-nix:latest"
          ];
        };

        server.connections.default = {
          url = config.services.forgejo.settings.server.ROOT_URL;
          uuid = cfg.runnerUuid;
        };
      };

      secrets.server.connections.default.token_url = cfg.runnerTokenFile;
    };

    ##
    # The module only puts gitMinimal on the path for non-host runners.
    ##
    systemd.services.forgejo-runner-CADANCE.path = lib.mkForce [
      pkgs.gitFull
    ];

    services.authelia.instances."${authelia.domain}".settings.identity_providers.oidc =
      lib.mkIf cfg.mcpEnabled
        {
          claims_policies.${mcpScope} = {
            access_token = [ "forgejo_aud" ];
            custom_claims.forgejo_aud.attribute = "forgejo_aud";
          };
          scopes.${mcpScope}.claims = [ "forgejo_aud" ];

          lifespans.custom.forgejo_mcp = {
            access_token = "1h";
            refresh_token = "180d";
            refresh_token_maximum = 0;
          };
        };

    systemd.services.forgejo-mcp = lib.mkIf cfg.mcpEnabled {
      description = "Forgejo MCP OAuth resource server";
      wantedBy = [ "multi-user.target" ];
      after = [
        "network-online.target"
        "forgejo.service"
        "caddy.service"
      ];
      wants = [ "network-online.target" ];

      environment = {
        FORGEJO_MCP_AUTHORIZATION_SERVER = "https://${authelia.host}";
        FORGEJO_MCP_RESOURCE = "${forgejoURL}/mcp";
        FORGEJO_MCP_SCOPES_SUPPORTED = "openid ${mcpScope} offline_access";
        FORGEJO_MCP_FORGEJO_JWT_ISSUER = "${forgejoURL}${mcpIssuerPath}";
      };

      serviceConfig = {
        DynamicUser = true;
        LoadCredential = "signing-key:${cfg.mcpSigningKeyFile}";
        ExecStart = ''
          ${lib.getExe forgejoMcp} \
            --transport http \
            --auth-mode resource-server \
            --host 127.0.0.1 \
            --http-port ${toString mcpPort} \
            --allowed-hosts ${cfg.hostName} \
            --url ${forgejoURL} \
            --forgejo-jwt-signing-key-file %d/signing-key
        '';
        Restart = "on-failure";
        RestartSec = "10s";
      };
    };

    cadance.auth.authelia.oidcProviders = lib.mkMerge [
      {
        "${cfg.oidcClientId}" = {
          client_name = "The Vault";
          authorization_policy = "two_factor";
          consent_mode = "implicit";
          redirect_uris = [
            "${forgejoURL}/user/oauth2/auth.vs49688.net/callback"
          ];
          scopes = [
            "openid"
            "profile"
            "email"
          ];
        };
      }
      (lib.mkIf cfg.mcpEnabled {
        "${cfg.mcpOidcClientId}" = {
          client_name = "git.vs49688.net MCP";
          lifespan = "forgejo_mcp";
          public = true;
          authorization_policy = "two_factor";
          consent_mode = "explicit";
          require_pkce = true;
          pkce_challenge_method = "S256";
          redirect_uris = [
            "https://chatgpt.com/connector_platform_oauth_redirect"
            "https://chat.vs49688.net/oauth/clients/mcp:cadance-git/callback"
            "http://127.0.0.1/callback"
            "http://localhost/callback"
            "http://127.0.0.1/mcp/oauth/callback"
            "http://localhost:8787/callback"
          ];
          audience = [ "${forgejoURL}/mcp" ];
          requested_audience_mode = "implicit";
          claims_policy = "forgejo_mcp";
          scopes = [
            "openid"
            "profile"
            "email"
            "forgejo_mcp"
            "offline_access"
          ];
          grant_types = [
            "authorization_code"
            "refresh_token"
          ];
          response_types = [ "code" ];
          access_token_signed_response_alg = "RS256";
          token_endpoint_auth_method = "none";
        };
      })
    ];

    services.caddy.virtualHosts."${cfg.hostName}".extraConfig = ''
      @local remote_ip 127.0.0.1 ::1 fe80::/10 ${lib.concatStringsSep " " cfg.localNetworks}

      @external not { remote_ip 127.0.0.1 ::1 }

      handle /metrics {
        log_skip

        handle @external {
          respond 403
        }

        reverse_proxy unix//run/forgejo/forgejo.sock {
          header_up X-Real-Ip {remote_host}
        }
      }

      ${lib.optionalString cfg.mcpEnabled ''
        @forgejo_mcp path /mcp /.well-known/oauth-protected-resource /.well-known/oauth-protected-resource/mcp ${mcpIssuerPath}/.well-known/openid-configuration ${mcpIssuerPath}/jwks.json
        handle @forgejo_mcp {
          reverse_proxy 127.0.0.1:${toString mcpPort}
        }
      ''}

      handle @local {
        reverse_proxy unix//run/forgejo/forgejo.sock {
          header_up X-Real-Ip {remote_host}
        }
      }

      log_skip /api/actions/runner.v1.RunnerService/FetchTask
      log_skip /api/actions/runner.v1.RunnerService/UpdateLog
      log_skip /api/actions/runner.v1.RunnerService/UpdateTask

      reverse_proxy unix//run/anubis/anubis-forgejo/anubis.sock {
        header_up X-Real-Ip {remote_host}
      }
    '';

    services.anubis.instances.forgejo = {
      enable = true;
      user = "caddy";
      group = "caddy";
      settings.TARGET = "unix:///run/forgejo/forgejo.sock";
      settings.COOKIE_DYNAMIC_DOMAIN = true;
      settings.difficulty = 5;
    };
  };
}
