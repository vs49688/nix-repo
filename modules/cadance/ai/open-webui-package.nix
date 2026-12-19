{ pkgs }:
let
  # Temporary workaround for https://github.com/open-webui/open-webui/issues/34216.
  openWebuiWithFrontendPatch = pkgs.open-webui.override {
    buildNpmPackage =
      args:
      (pkgs.buildNpmPackage args).overrideAttrs (old: {
        patches = (old.patches or [ ]) ++ [ ./static-public-oauth-frontend.patch ];
      });
  };
in
openWebuiWithFrontendPatch.overrideAttrs (old: {
  patches = (old.patches or [ ]) ++ [ ./static-public-oauth-backend.patch ];

  propagatedBuildInputs =
    old.propagatedBuildInputs
    ++ (with pkgs.python3Packages; [
      psycopg2
    ]);
})
