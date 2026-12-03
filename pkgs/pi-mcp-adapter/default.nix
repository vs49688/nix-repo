{
  lib,
  buildNpmPackage,
  fetchFromGitHub,
  fetchNpmDeps,
  python3,
}:

buildNpmPackage (finalAttrs: {
  pname = "pi-mcp-adapter";
  version = "5.2.0";

  src = fetchFromGitHub {
    owner = "nicobailon";
    repo = "pi-mcp-adapter";
    tag = "v${finalAttrs.version}";
    hash = "sha256-5rqEGUxi0jA7ExKh4i2KEQOHgZ3vJuZ0bf16NY23Res=";
  };

  ##
  # Published as TypeScript: Pi transpiles the `pi.extensions` entry itself, and
  # the two .js files next to it are checked in, so the tag is the whole
  # artefact.
  #
  # @napi-rs/keyring is dropped rather than carried. It resolves one of twelve
  # architecture-specific packages at install time, which makes the dependency
  # cache per-system, and its .node has no RPATH so NixOS needs autoPatchelf.
  # Nothing here stores credentials in a keyring -- static-token MCP servers
  # never reach it, and the extension loads it lazily behind a fallback that
  # throws only when it is actually used. A linux-only variant that keeps it
  # would add autoPatchelfHook and a per-system npmDeps hash.
  ##
  postPatch = ''
    python3 ${../pi-lsp-extension/prune-dev-deps.py} --drop=@napi-rs/keyring \
      package.json package-lock.json
  '';

  npmDeps = fetchNpmDeps {
    name = "${finalAttrs.pname}-${finalAttrs.version}-npm-deps";

    inherit (finalAttrs) src postPatch;

    nativeBuildInputs = [ python3 ];

    hash = "sha256-hvJ3YnrF2pEqN1FNvnAn/pn9SXg9tFr4j4+s0o15Gos=";
  };

  npmFlags = [ "--legacy-peer-deps" ];

  ##
  # Nothing to build, and the default install hook would create an npm prefix.
  # Pi loads a local package in place, so the output root is the package
  # directory: the source tree as published, plus the runtime dependency tree.
  ##
  dontNpmBuild = true;
  dontNpmInstall = true;

  # Pi launches its own runners with process.execPath; patching the unused CLI
  # shebang would pull a second Node into this closure.
  dontPatchShebangs = true;

  installPhase = ''
    runHook preInstall

    if [ -e node_modules/@earendil-works ] || [ -e node_modules/typebox ]; then
      echo "error: host-provided Pi packages must not be installed in the package output" >&2
      exit 1
    fi

    if find node_modules -name '*.node' | grep -q .; then
      echo "error: native bindings must not be installed; they need patching per system" >&2
      exit 1
    fi

    mkdir -p $out
    tar -cf - \
      --exclude=./test --exclude=./tests --exclude=./examples \
      --exclude=./scripts --exclude=./.github \
      . | tar -xf - -C $out

    runHook postInstall
  '';

  meta = with lib; {
    description = "Pi coding agent adapter for Model Context Protocol servers";
    homepage = "https://github.com/nicobailon/pi-mcp-adapter";
    license = licenses.mit;
    maintainers = with maintainers; [ zane ];
  };
})
