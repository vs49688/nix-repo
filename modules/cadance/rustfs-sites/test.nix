{
  pkgs ? import <nixpkgs> { },
}:
let
  plan =
    buckets:
    import ./policy.nix {
      inherit (pkgs) lib;
      inherit buckets;
    };
  plans = pkgs.writeText "site-test-plans.json" (
    builtins.toJSON [
      (plan {
        pages.deploy = true;
        docs.deploy = true;
        other.deploy = false;
      })
      (plan { docs.deploy = true; })
      (plan { })
    ]
  );
  provision = pkgs.callPackage ./package.nix { };
in
pkgs.runCommand "test-rustfs-sites"
  {
    nativeBuildInputs = with pkgs; [
      curl
      go
      jq
      openssl
      rclone
      rustfs
      shellcheck
    ];
  }
  ''
    (
      tmp=$(mktemp -d)
      export HOME=$tmp GOCACHE=$tmp/go-cache CGO_ENABLED=0
      mkdir -p "$tmp/src"
      cp ${./go.mod} "$tmp/src/go.mod"
      cp ${./main.go} "$tmp/src/main.go"
      cd "$tmp/src"
      test -z "$(gofmt -l .)"
      go vet ./...
    )
    cp ${./test.sh} test.sh
    shellcheck test.sh
    PROVISION=${provision}/bin/rustfs-sites bash test.sh ${plans}
    touch "$out"
  ''
