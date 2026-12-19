{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.cadance.rustfsSites;
  authCfg = config.cadance.auth.authelia;
  rustfs = config.services.rustfs;
  bucketName = name: "sites-${name}";
  plan = import ./policy.nix {
    inherit lib bucketName;
    buckets = lib.mapAttrs (_: site: { deploy = site.deploySecretFile != null; }) cfg.buckets;
  };
  deploySecret = lib.mapAttrs' (
    name: site: lib.nameValuePair (bucketName name) site.deploySecretFile
  ) cfg.buckets;
  credential =
    key: spec:
    let
      path =
        if spec.parent == "sites-caddy" then cfg.caddySecretFile else deploySecret.${spec.checkBucket};
    in
    "${key}:${path}";
  manifest = pkgs.writeText "rustfs-sites.json" (builtins.toJSON plan);
  provision = pkgs.callPackage ./package.nix { };
  served = lib.filterAttrs (_: site: site.virtualHost != null) cfg.buckets;
in
{
  options.cadance.rustfsSites = {
    enable = lib.mkEnableOption "provisioning private RustFS site buckets and scoped credentials";
    caddySecretFile = lib.mkOption {
      type = lib.types.externalPath;
      description = "Runtime path to the shared read-only Caddy secret. Required when there are sites.";
    };
    buckets = lib.mkOption {
      default = { };
      description = "Buckets readable by Caddy. Each deployed site gets its own Forgejo key.";
      type = lib.types.attrsOf (
        lib.types.submodule {
          options = {
            deploySecretFile = lib.mkOption {
              type = lib.types.nullOr lib.types.externalPath;
              default = null;
              description = "Runtime path to this site’s Forgejo secret. Leave unset for read-only sites.";
            };
            virtualHost = lib.mkOption {
              type = lib.types.nullOr lib.types.str;
              default = null;
              description = "Hostname to serve this bucket on through Caddy’s S3 filesystem.";
            };
            authenticated = lib.mkOption {
              type = lib.types.bool;
              default = true;
              description = "Require Authelia two-factor access for this site’s virtual host.";
            };
          };
        }
      );
    };
  };

  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion = rustfs.enable;
        message = "cadance.rustfsSites requires the local RustFS service.";
      }
      {
        assertion = lib.all (
          name: builtins.match "[a-z0-9][a-z0-9-]{1,61}[a-z0-9]" name != null
        ) plan.buckets;
        message = "Use 3–63 lowercase letters, digits or internal hyphens for site buckets.";
      }
      {
        assertion = served == { } || config.services.caddy.enable;
        message = "cadance.rustfsSites virtualHost requires services.caddy.";
      }
    ];

    systemd.services.rustfs-sites = {
      description = "Provision private static sites in RustFS";
      wantedBy = [ "multi-user.target" ];
      after = [ "rustfs.service" ];
      requires = [ "rustfs.service" ];
      partOf = [ "rustfs.service" ];

      serviceConfig = {
        Type = "oneshot";
        RemainAfterExit = true;
        DynamicUser = true;
        EnvironmentFile = rustfs.environmentFile;
        LoadCredential = lib.mapAttrsToList credential plan.keys;
        ExecStart = "${provision}/bin/rustfs-sites ${manifest}";
        UMask = "0077";
        PrivateTmp = true;
        ProtectSystem = "strict";
        ProtectHome = true;
        NoNewPrivileges = true;
        IPAddressDeny = "any";
        IPAddressAllow = "localhost";
        TimeoutStartSec = "90s";
      };
      environment.SITES_ADDRESS = rustfs.settings.RUSTFS_ADDRESS;
    };

    services.caddy.globalConfig = lib.concatStringsSep "\n" (
      lib.mapAttrsToList (name: _: ''
        filesystem ${bucketName name} s3 {
          bucket ${bucketName name}
          region us-east-1
          endpoint http://${rustfs.settings.RUSTFS_ADDRESS}
          use_path_style
        }
      '') served
    );

    services.caddy.virtualHosts = lib.mapAttrs' (
      name: site:
      lib.nameValuePair site.virtualHost {
        extraConfig =
          lib.optionalString site.authenticated ''
            ${authCfg.caddyForwardAuthSnippet { }}
          ''
          + ''
            file_server {
              fs ${bucketName name}
            }
          '';
      }
    ) served;

    cadance.auth.authelia.accessRules = lib.concatMapAttrs (
      name: site:
      lib.optionalAttrs site.authenticated {
        ${site.virtualHost} = [
          {
            policy = "two_factor";
            subject = [
              [ "user:zane" ]
            ];
          }
          {
            policy = "deny";
          }
        ];
      }
    ) served;
  };
}
