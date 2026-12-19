{
  callPackage,
  nodejs,
  wrangler,
  gnused,
  tea,
  jq,
  niks3,
  nix-update,
  rclone,
  flakeVersion,
}:
callPackage ./docker.nix {
  name = "git.vs49688.net/oci/forgejo-ci-nix";
  bundleNixpkgs = false;
  extraPkgs = [
    nodejs # For Actions
    wrangler # For Cloudflare
    gnused # For forgejo-release
    tea # For forgejo-release
    jq # For forgejo-release
    niks3
    nix-update
    rclone
  ];
  Labels = { };

  tag = flakeVersion;

  nixConf = {
    experimental-features = [
      "nix-command"
      "flakes"
    ];

    trusted-public-keys = [
      "cache.nixos.org-1:6NCHdD59X431o0gWypbMrAURkbJ16ZPMQFGspcDShjY="
      "cache-vs49688-net-1:Xjaahyq7Wg/9WbLvLpnyIpRYi0PMruu0OLmcz7xbLVg="
    ];
  };
}
