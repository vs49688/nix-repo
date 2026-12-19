# A parent's grants cover all its sites. Only child credentials leave the host.
{ lib, buckets, bucketName ? (name: "sites-${name}") }:
let
  sites = builtins.attrNames buckets;
  deployed = lib.filter (name: buckets.${name}.deploy) sites;
  arn = name: "arn:aws:s3:::${bucketName name}";

  policy = names: write: {
    Version = "2012-10-17";
    Statement =
      if names == [ ] then
        [
          {
            Effect = "Deny";
            Action = [ "s3:*" ];
            Resource = [ "arn:aws:s3:::*" ];
          }
        ]
      else
        [
          {
            Effect = "Allow";
            Action = [
              "s3:ListBucket"
              "s3:GetBucketLocation"
            ];
            Resource = map arn names;
          }
          {
            Effect = "Allow";
            Action = [ "s3:GetObject" ] ++ lib.optionals write [
              "s3:PutObject"
              "s3:DeleteObject"
              "s3:AbortMultipartUpload"
            ];
            Resource = map (name: "${arn name}/*") names;
          }
        ];
  };
in
{
  # Prefix of the canned policy names and the service-account name.
  owner = "cadance-rustfs";
  buckets = map bucketName sites;
  parents = {
    sites-caddy = policy sites false;
    sites-forgejo = policy deployed true;
  };
  keys = lib.optionalAttrs (sites != [ ]) {
    caddy-sites = {
      parent = "sites-caddy";
      checkBucket = bucketName (builtins.head sites);
      scope = policy sites false;
    };
  } // lib.mapAttrs' (
    name: _: lib.nameValuePair "forgejo-${name}" {
      parent = "sites-forgejo";
      checkBucket = bucketName name;
      scope = policy [ name ] true;
    }
  ) (lib.filterAttrs (_: bucket: bucket.deploy) buckets);
}
