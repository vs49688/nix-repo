{
  lib,
  buildNpmPackage,
  fetchFromGitHub,
  fetchNpmDeps,
  fetchurl,
  python3,
}:

let
  version = "0.90.0";

  ##
  # The published tarball is the only artefact carrying the built output:
  # upstream commits index.ts and produces index.js and bundle/ in its release
  # pipeline, so the tag cannot be built into what npm would install. The tag is
  # fetched for the manifest and lockfile the dependency cache is derived from;
  # everything installed below comes from the tarball.
  ##
  published = fetchurl {
    url = "https://registry.npmjs.org/pi-subagents/-/pi-subagents-${version}.tgz";
    hash = "sha256-mf/FM8IR7ZQlsLaUHnUAYVyudxCeaFUbjegz3jmjRgo=";
  };
in
buildNpmPackage (finalAttrs: {
  pname = "pi-subagents";
  inherit version;

  src = fetchFromGitHub {
    owner = "nicobailon";
    repo = "pi-subagents";
    tag = "v${version}";
    hash = "sha256-I8vK89gZ2o6nTL3N0vvE2/BHJVGJMS4m/VspBlsGYvE=";
  };

  ##
  # Upstream keeps Pi's own packages and its build tools in devDependencies, and
  # their lockfile entries abort prefetch-npm-deps. Nothing here is built from
  # source, so the lock is cut to the runtime closure; Pi supplies the peers.
  ##
  postPatch = ''
    python3 ${../pi-lsp-extension/prune-dev-deps.py} package.json package-lock.json
  '';

  npmDeps = fetchNpmDeps {
    name = "${finalAttrs.pname}-${finalAttrs.version}-npm-deps";

    inherit (finalAttrs) src postPatch;

    nativeBuildInputs = [ python3 ];

    hash = "sha256-n7Bcd+IwYcp/3q0I3F8pWQmfYEn5LDBhMw9mzR1CsGM=";
  };

  npmFlags = [ "--legacy-peer-deps" ];

  ##
  # There is nothing to build, and the default install hook would create an npm
  # prefix. Pi loads a local package in place, so the output root is the package
  # directory: the published manifest, the runtime dependency tree, and the
  # built artefacts straight out of the tarball.
  ##
  dontNpmBuild = true;
  dontNpmInstall = true;

  # Pi launches its own runners with process.execPath; patching the unused
  # install helper's shebang would pull a second Node into this closure.
  dontPatchShebangs = true;

  installPhase = ''
    runHook preInstall

    if [ -e node_modules/@earendil-works ] || [ -e node_modules/typebox ]; then
      echo "error: host-provided Pi packages must not be installed in the package output" >&2
      exit 1
    fi

    mkdir -p $out
    tar xzf ${published} -C $out --strip-components=1
    cp -r node_modules $out/

    runHook postInstall
  '';

  meta = with lib; {
    description = "Pi coding agent extension for delegation, workflows and scheduled runs";
    homepage = "https://github.com/nicobailon/pi-subagents";
    license = licenses.mit;
    maintainers = with maintainers; [ zane ];
  };
})
