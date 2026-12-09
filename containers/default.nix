{
  lib,
  imagePrefix,
  flakeVersion,
  pkgs,
}:
let
  callPackage = lib.callPackageWith (pkgs // { inherit imagePrefix flakeVersion; });
in
{
  inherit imagePrefix;

  mangostwo-realmd = callPackage ./mangostwo-realmd { };
  mangostwo-mangosd = callPackage ./mangostwo-mangosd { };

  forgejo-ci-nix = callPackage ./forgejo-ci-nix { };

  navidrome = throw "navidrome container has been removed, use Navidrome >= 0.58 for multiple libraries.";
}
