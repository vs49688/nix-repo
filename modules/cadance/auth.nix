{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.cadance.auth;

  totpIssuer = cfg.authelia.host;
  webauthnDisplayName = cfg.authelia.host;

  autheliaServiceName = "authelia-${cfg.authelia.domain}";

  oidcSecretName = clientId: "oidc_client_${clientId}";

  forwardAuthEndpointName = "forward-auth";

  yamlFormat = pkgs.formats.yaml { };
in
{
  options.cadance.auth = with lib; {
    enable = mkEnableOption "Enable CADANCE Auth";

    localNetworks = mkOption {
      type = types.listOf types.str;
      default = [ ];
    };

    lldap = mkOption {
      type = types.submodule {
        options = {
          host = mkOption {
            type = types.str;
            example = "id.example.com";
          };

          baseDN = mkOption {
            type = types.str;
            description = "LLDAP Base DN";
            example = "dc=example,dc=com";
          };

          adminUserEmail = mkOption {
            type = types.str;
          };

          adminUserDN = mkOption {
            type = types.str;
          };

          jwtSecretFile = mkOption {
            type = types.str;
            description = "Used in LLDAP_JWT_SECRET_FILE. Mounted as a systemd secret";
          };

          userPassFile = mkOption {
            type = types.str;
            description = "Used in LLDAP_LDAP_USER_PASS_FILE. Mounted as a systemd secret";
          };

          keyFile = mkOption {
            type = types.str;
            description = "Used in LLDAP_KEY_FILE. Mounted as a systemd secret";
          };
        };
      };
    };

    authelia = mkOption {
      type = types.submodule {
        options = {
          host = mkOption {
            type = types.str;
            description = "Authelia Hostname";
            example = "auth.example.com";
          };

          domain = mkOption {
            type = types.str;
            example = "example.com";
          };

          ldapPasswordFile = mkOption {
            type = types.str;
            description = "Used in AUTHELIA_AUTHENTICATION_BACKEND_LDAP_PASSWORD_FILE. Mounted as a systemd secret";
          };

          jwtSecretFile = mkOption {
            type = types.str;
            description = "Used in AUTHELIA_IDENTITY_VALIDATION_RESET_PASSWORD_JWT_SECRET_FILE. Mounted as a systemd secret";
          };

          storageEncryptionKeyFile = mkOption {
            type = types.str;
            description = "Used in AUTHELIA_STORAGE_ENCRYPTION_KEY_FILE. Mounted as a systemd secret";
          };

          sessionSecretFile = mkOption {
            type = types.str;
            description = "Used in AUTHELIA_SESSION_SECRET_FILE. Mounted as a systemd secret";
          };

          oidcHmacSecretFile = mkOption {
            type = types.str;
            description = "Used in AUTHELIA_IDENTITY_PROVIDERS_OIDC_HMAC_SECRET_FILE. Mounted as a systemd secret";
          };

          smtpAddress = mkOption {
            type = types.str;
            example = "submissions://smtp.example.com:465";
          };

          smtpUsername = mkOption {
            type = types.str;
            example = "noreply@example.com";
          };

          smtpSender = mkOption {
            type = types.str;
            example = "Authelia <noreply@cadance.example.com>";
          };

          smtpPasswordFile = mkOption {
            type = types.str;
            description = "Used in AUTHELIA_NOTIFIER_SMTP_PASSWORD_FILE. Mounted as a systemd secret";
          };

          jwksKey = mkOption {
            type = types.str;
          };

          oidcSecretFn = mkOption {
            type = types.functionTo types.str;
          };

          oidcVerifierClientIds = mkOption {
            type = types.listOf types.str;
            internal = true;
            readOnly = true;
            default = lib.attrNames (
              lib.filterAttrs (
                _: client: !client.public && lib.hasPrefix "client_secret_" client.token_endpoint_auth_method
              ) cfg.authelia.oidcProviders
            );
          };

          # https://www.authelia.com/configuration/identity-providers/openid-connect/clients
          oidcProviders = mkOption {
            type = types.attrsOf (
              types.submodule (
                { config, ... }: {
                  freeformType = yamlFormat.type;

                  options = {
                    client_name = mkOption {
                      type = types.str;
                    };

                    public = mkOption {
                      type = types.bool;
                      default = false;
                    };

                    redirect_uris = mkOption {
                      type = types.listOf types.str;
                    };

                    audience = mkOption {
                      type = types.nullOr (types.listOf types.str);
                      default = null;
                    };

                    scopes = mkOption {
                      type = types.listOf types.str;
                    };

                    grant_types = mkOption {
                      type = types.listOf types.str;
                      default = [ "authorization_code" ];
                    };

                    response_types = mkOption {
                      type = types.listOf types.str;
                      default = [ "code" ];
                    };

                    authorization_policy = mkOption {
                      type = types.enum [
                        "one_factor"
                        "two_factor"
                      ]; # TODO: expand to include $.identity_providers.oidc.authorization_policies
                      default = "two_factor";
                    };

                    lifespan = mkOption {
                      type = types.nullOr types.str; # TODO: make enum of $.identity_providers.oidc.identity.lifespans.custom keys
                      default = null;
                    };

                    claims_policy = mkOption {
                      type = types.nullOr types.str; # TODO: make enum of $.identity_providers.oidc.claims_policies keys
                      default = null;
                    };

                    requested_audience_mode = mkOption {
                      type = types.enum [
                        "explicit"
                        "implicit"
                      ];
                      default = "explicit";
                    };

                    consent_mode = mkOption {
                      type = types.enum [
                        "auto"
                        "explicit"
                        "implicit"
                        "pre-configured"
                      ];

                      default = "auto";
                    };

                    require_pkce = mkOption {
                      type = types.nullOr types.bool;
                      default = null;
                    };

                    pkce_challenge_method = mkOption {
                      type = types.nullOr (
                        types.enum [
                          ""
                          "plain"
                          "S256"
                        ]
                      );
                      default = null;
                    };

                    id_token_signed_response_alg = mkOption {
                      type = types.str;
                      default = "RS256";
                    };

                    access_token_signed_response_alg = mkOption {
                      type = types.str;
                      default = "none";
                    };

                    userinfo_signed_response_alg = mkOption {
                      type = types.str;
                      default = "none";
                    };

                    token_endpoint_auth_method = mkOption {
                      type = types.enum [
                        "client_secret_basic"
                        "client_secret_post"
                        "client_secret_jwt"
                        "private_key_jwt"
                        "none"
                      ];
                      default = if config.public then "none" else "client_secret_basic";
                    };
                  };
                }
              )
            );
          };

          # https://www.authelia.com/configuration/security/access-control/
          accessRules = mkOption {
            type = types.attrsOf (
              types.listOf (
                types.submodule {
                  options = {
                    policy = mkOption {
                      type = types.enum [
                        "deny"
                        "bypass"
                        "one_factor"
                        "two_factor"
                      ];

                      default = "deny";
                    };

                    subject = mkOption {
                      type = types.nullOr (types.listOf (types.listOf types.str));
                      default = null;
                    };

                    resources = mkOption {
                      type = types.nullOr (types.listOf types.str);
                      default = null;
                    };

                    query = mkOption {
                      type = types.nullOr (types.listOf (types.listOf types.attrs));
                      default = null;
                    };
                  };
                }
              )
            );

            default = { };
          };

          caddyForwardAuthSnippet = mkOption {
            readOnly = true;
            type = types.functionTo types.str;
            default =
              {
                matcher ? "",
                copy_headers ? [ ],
              }:
              ''
                forward_auth ${matcher} unix//run/authelia/authelia.sock {
                  uri /api/authz/${forwardAuthEndpointName}
                  ${lib.optionalString (
                    copy_headers != [ ]
                  ) "copy_headers ${lib.concatStringsSep " " copy_headers}"}
                }
              '';
          };
        };
      };
    };
  };

  config = lib.mkIf cfg.enable {

    services.postgresql.enable = true;

    services.postgresql.ensureDatabases = [
      "lldap"
      "authelia"
    ];

    services.postgresql.ensureUsers = [
      {
        name = "lldap";
        ensureDBOwnership = true;
      }
      {
        name = "authelia";
        ensureDBOwnership = true;
      }
    ];

    users.groups.authelia = {
      members = [ "caddy" ];
    };
    users.users.authelia.group = "authelia";
    users.users.authelia.isSystemUser = true;

    ##
    # LLDAP
    ##
    services.lldap = {
      enable = true;
      settings = {
        http_host = "127.0.0.1";
        http_port = 17170;

        ldap_host = "127.0.0.1";
        ldap_base_dn = cfg.lldap.baseDN;
        ldap_user_email = cfg.lldap.adminUserEmail;
        ldap_user_dn = cfg.lldap.adminUserDN;

        database_url = "postgres:///lldap?user=lldap&host=/run/postgresql";
      };

      # %d = Credentials directory
      # https://www.freedesktop.org/software/systemd/man/latest/systemd.unit.html
      environment.LLDAP_JWT_SECRET_FILE = "%d/jwt_secret";
      environment.LLDAP_LDAP_USER_PASS_FILE = "%d/user_pass";
      environment.LLDAP_KEY_FILE = "%d/key_file";
    };

    systemd.services.lldap = {
      wants = [ "postgresql.target" ];
      after = [ "postgresql.target" ];

      serviceConfig = {
        LoadCredential = [
          "jwt_secret:${cfg.lldap.jwtSecretFile}"
          "user_pass:${cfg.lldap.userPassFile}"
          "key_file:${cfg.lldap.keyFile}"
        ];

        Restart = "always";
        RestartSec = "5s";
      };
    };

    ##
    # Authelia
    ##
    services.redis.servers."authelia" = {
      enable = true;
    };

    services.authelia.instances."${cfg.authelia.domain}" = {
      enable = true;

      user = "authelia";
      group = "authelia";

      # https://www.authelia.com/configuration/methods/secrets/#environment-variables
      environmentVariables.AUTHELIA_AUTHENTICATION_BACKEND_LDAP_PASSWORD_FILE = "%d/ldap_password";
      environmentVariables.AUTHELIA_STORAGE_ENCRYPTION_KEY_FILE = "%d/storage_encryption_key";
      environmentVariables.AUTHELIA_SESSION_SECRET_FILE = "%d/session_secret";
      environmentVariables.AUTHELIA_IDENTITY_VALIDATION_RESET_PASSWORD_JWT_SECRET_FILE = "%d/jwt_secret";
      environmentVariables.AUTHELIA_IDENTITY_PROVIDERS_OIDC_HMAC_SECRET_FILE = "%d/oidc_hmac_secret";
      environmentVariables.AUTHELIA_NOTIFIER_SMTP_PASSWORD_FILE = "%d/smtp_password";

      environmentVariables.X_AUTHELIA_CONFIG_FILTERS = "template";

      settings.log.level = "info";

      settings.theme = "dark";
      settings.telemetry.metrics.enabled = true;
      settings.server.address = "unix:///run/authelia/authelia.sock?umask=0117";
      settings.server.endpoints.authz.${forwardAuthEndpointName}.implementation = "ForwardAuth";

      settings.default_2fa_method = "totp";

      settings.authentication_backend = {
        refresh_interval = "1m";

        ldap = {
          implementation = "lldap";
          address = "ldap://${config.services.lldap.settings.ldap_host}:${toString config.services.lldap.settings.ldap_port}"; # FIXME
          base_dn = cfg.lldap.baseDN;
          user = "uid=svc_authelia,ou=people,${cfg.lldap.baseDN}";
          users_filter = "(&(|({username_attribute}={input})({mail_attribute}={input}))(objectClass=person)(memberOf=cn=SSO Users,ou=groups,${cfg.lldap.baseDN}))";

          attributes.extra.forgejoMcpAudience = {
            name = "forgejo_aud";
            multi_valued = false;
            value_type = "string";
          };
        };

        # NB: Make sure the user is in the lldap_password_manager group
        password_reset.disable = false;
        password_change.disable = false;
      };

      settings.storage.postgres = {
        address = "unix:///var/run/postgresql";
        servers = [ ];
        database = "authelia";
        username = "authelia";
        schema = "public";
      };

      settings.totp = {
        disable = false;
        issuer = totpIssuer;
      };

      settings.webauthn = {
        disable = false;
        display_name = webauthnDisplayName;
      };

      settings.duo_api = {
        disable = true;
      };

      # TODO: maybe configure settings.ntp?

      settings.definitions = {
        network.internal = cfg.localNetworks;
      };

      # NB: This does _NOT_ affect OIDC clients.
      settings.access_control = {
        default_policy = "deny";

        rules = [
          {
            domain = cfg.lldap.host;
            policy = "two_factor";
          }
        ]
        ++ lib.concatLists (
          lib.mapAttrsToList (
            domain: rules:
            map (rule: { inherit domain; } // lib.filterAttrs (_: value: value != null) rule) rules
          ) cfg.authelia.accessRules
        );
      };

      settings.session = {
        redis.host = config.services.redis.servers.authelia.unixSocket;

        # https://www.authelia.com/configuration/prologue/common/#duration
        expiration = "1w";
        inactivity = "1d";
        remember_me = "1M";

        cookies = [
          {
            name = "authelia_session";
            domain = cfg.authelia.domain;
            authelia_url = "https://${cfg.authelia.host}";
          }
        ];
      };

      settings.notifier.smtp = {
        address = cfg.authelia.smtpAddress;
        username = cfg.authelia.smtpUsername;
        sender = cfg.authelia.smtpSender;
      };

      secrets.manual = true; # DIY

      settings.identity_providers.oidc.cors = {
        endpoints = [
          "authorization"
          "token"
          "revocation"
          "introspection"
        ];
        allowed_origins = [
          "https://${cfg.authelia.host}"
        ];

        allowed_origins_from_client_redirect_uris = false;
      };

      settings.identity_providers.oidc.clients =
        let
          clients = lib.mapAttrsToList (
            clientId: client:
            let
              withoutNulls = lib.filterAttrs (_: value: value != null) client;
            in
            {
              client_id = clientId;
            }
            // withoutNulls
            // lib.optionalAttrs (builtins.elem clientId cfg.authelia.oidcVerifierClientIds) {
              client_secret = "{{ secret `/run/credentials/${autheliaServiceName}.service/${oidcSecretName clientId}` }}";
            }
          ) cfg.authelia.oidcProviders;
        in
        lib.sortOn (v: v.client_id) clients;

      settingsFiles = [
        # Nix's YAML generator can't handle these
        (pkgs.writeTextFile {
          name = "authelia-jwks.yml";
          text = ''
            identity_providers:
              oidc:
                jwks:
                  - algorithm: RS256
                    use: sig
                    key: {{ secret "/run/credentials/${autheliaServiceName}.service/oidc_jwks_key" | mindent 10 "|" | msquote }}
          '';
        })
      ];
    };

    systemd.services."${autheliaServiceName}" = {
      requires = [
        "postgresql.target"
      ];

      serviceConfig = {
        LoadCredential = [
          "jwt_secret:${cfg.authelia.jwtSecretFile}"
          "storage_encryption_key:${cfg.authelia.storageEncryptionKeyFile}"
          "session_secret:${cfg.authelia.sessionSecretFile}"
          "ldap_password:${cfg.authelia.ldapPasswordFile}"
          "oidc_hmac_secret:${cfg.authelia.oidcHmacSecretFile}"
          "oidc_jwks_key:${cfg.authelia.jwksKey}"
          "smtp_password:${cfg.authelia.smtpPasswordFile}"
        ]
        ++ map (
          clientId: "${oidcSecretName clientId}:${cfg.authelia.oidcSecretFn clientId}"
        ) cfg.authelia.oidcVerifierClientIds;

        RuntimeDirectory = "authelia";

        SupplementaryGroups = [
          config.services.redis.servers.authelia.group
        ];
      };
    };

    services.caddy.virtualHosts."${cfg.authelia.host}".extraConfig = ''
      encode zstd gzip

      reverse_proxy unix//run/authelia/authelia.sock {
        header_up X-Real-Ip {remote_host}
      }
    '';

    services.caddy.virtualHosts."${cfg.lldap.host}".extraConfig = ''
      ${cfg.authelia.caddyForwardAuthSnippet { }}

      reverse_proxy http://${config.services.lldap.settings.http_host}:${toString config.services.lldap.settings.http_port}
    '';
  };
}
