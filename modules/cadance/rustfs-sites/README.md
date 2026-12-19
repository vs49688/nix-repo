# Private RustFS sites

CADANCE uses two IAM users for its static sites. Only the provisioning unit
gets the existing RustFS admin environment file. It creates the parents with
random passwords and discards those passwords. Applications use service accounts.

| Parent | Access key ID | Scope |
| --- | --- | --- |
| `sites-caddy` | `caddy-sites` | List and read all declared site buckets |
| `sites-forgejo` | `forgejo-pages` | Sync the contents of `pages` only |
| `sites-forgejo` | `forgejo-docs` | Sync the contents of `docs` only, if declared |

Each parent gets a named IAM policy covering its buckets. Each child also
gets an explicit inline policy. RustFS requires both policies to allow an
operation. Never issue a Forgejo key with inherited access to all the sites.

## Configuration

Give the module absolute paths to secret files outside the Nix store.
A bucket with no `deploySecretFile` gets no Forgejo key. Each bucket is created
in RustFS as `sites-<name>`: `pages` becomes `sites-pages`.

```nix
cadance.rustfsSites = {
  enable = true;
  caddySecretFile = "/run/secrets/web-reader";
  buckets = {
    pages = {
      deploySecretFile = "/run/secrets/pages-writer";
      virtualHost = "pages.example.com";
    };
    docs.deploySecretFile = "/run/secrets/docs-writer";
    manuals = { };
  };
};
```

A bucket with `virtualHost` is served on that hostname through Caddy's
`caddy-fs-s3` filesystem: the module adds the named filesystem to
`services.caddy.globalConfig` and the site to `services.caddy.virtualHosts`,
behind Authelia unless `authenticated = false`. An authenticated site gets an
access rule allowing `group:SSO Users` with two factors, then a `deny` fallback. Caddy reads the read-only
key’s secret from its environment, which the host supplies as an env file
through `sops.templates`.

The host supplies the files and restarts `rustfs-sites.service` after rotation.
Use a distinct 32–64 character URL-safe secret for each key, for example
`openssl rand -hex 20`. systemd passes the files through `LoadCredential`.
The unit reuses `services.rustfs.environmentFile` for admin access.

## Enable on CADANCE

1. Nothing needs creating in RustFS beforehand: the module creates and owns the
   users `sites-caddy` and `sites-forgejo` and the policies
   `cadance-rustfs-sites-caddy` and `cadance-rustfs-sites-forgejo` itself. Do not
   use those names for anything
   else — an existing policy of that name is overwritten and an existing user is
   taken over. Use new buckets or dedicated private buckets without bucket
   policies. A deployment can delete any object in its bucket.
2. In the CADANCE SOPS file, add `rustfs/sites/caddy` and
   `rustfs/sites/forgejo/pages`. Keep the existing `rustfs/env`.
   The host declares the secrets and restart triggers in
   [its configuration](../../../hosts/cadance/default.nix).
3. Set `cadance.rustfsSites.enable = true` on the host and switch the system.
   Check `systemctl status rustfs-sites` and `journalctl -u rustfs-sites`.
4. Supply the `caddy-sites` secret to Caddy through a `sops.templates` env file
   (`AWS_ACCESS_KEY_ID=caddy-sites`, `AWS_SECRET_ACCESS_KEY` from
   `rustfs/sites/caddy`) and `services.caddy.environmentFile`, with
   `restartUnits = [ "caddy.service" ]` on the template.
   Put only the `forgejo-pages` secret in the Pages repository's Actions secrets.
   Keep access to the website behind Authelia. Leave ACLs unset in rclone and
   use `rclone sync public/ site:sites-pages --s3-no-check-bucket` with the scoped key.
   A normal Hugo build excludes drafts. Sync also removes obsolete objects.

## How it works

The Go provisioner signs loopback requests to S3 and `/rustfs/admin/v3`
with SigV4. Before making changes it reads the credentials once and checks
the service accounts under both parents, including retired keys. It looks
up each requested key by ID as well, since another parent may own it.

An existing key must belong to the expected parent, carry the plan's owner
marker and have an explicit policy. Only a missing key is created. If
creation fails, the run stops without attempting an update.

The provisioner checks the buckets for existing policies, resets each
reserved parent user's password to a random value and discards it. It
applies the child credentials and scopes before writing or attaching the
parent policies. This keeps a retired key from regaining access if the
replacement secret is missing or RustFS rejects the rotation. A final
listing probe uses each key to check access to its designated bucket.

### Rotation and removal

For rotation, change the secret file and update the corresponding consumer.
Changing the secret invalidates the old one after provisioning. Removing a
bucket narrows the parent grants on the next successful run. Objects and old
service account records remain in RustFS. Use a fresh secret when re-adding
a site. To retire all sites, apply `buckets = { };` with the unit enabled first.
Disabling the unit alone leaves existing grants in place.

Changes are applied individually. A failure does not roll back earlier
writes. Avoid concurrent IAM edits during provisioning. Review any other
policies and group memberships on the reserved users before enabling the
unit. Keep unrelated buckets, including the binary cache, out of this
configuration.

## Local integration test

From the repository root with the CADANCE nixpkgs pin, run

```sh
nix build --impure --no-link -L --expr '
  let flake = builtins.getFlake (toString ./.);
  in import ./modules/cadance/rustfs-sites/test.nix {
    pkgs = flake.inputs.nixpkgs-cadance.legacyPackages.x86_64-linux;
  }'
```

The test starts a disposable loopback RustFS server, populates test buckets
and runs a real rclone sync. It checks anonymous access, read-only access,
cross-site isolation, rotation, removal, successful and failed site restores,
and refusal of unrestricted accounts and keys belonging to another parent.
