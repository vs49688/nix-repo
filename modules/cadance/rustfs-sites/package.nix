{ lib, buildGoModule }:
buildGoModule {
  pname = "rustfs-sites";
  version = "0.1.0";
  src = lib.fileset.toSource {
    root = ./.;
    fileset = lib.fileset.unions [
      ./go.mod
      ./main.go
    ];
  };

  vendorHash = null;
}
