{
  lib,
  buildNpmPackage,
  fetchFromGitHub,
  fetchNpmDeps,
  python3,
}:

buildNpmPackage (finalAttrs: {
  pname = "pi-mcp-adapter";
  version = "7.0.1";

  src = fetchFromGitHub {
    owner = "nicobailon";
    repo = "pi-mcp-adapter";
    tag = "v${finalAttrs.version}";
    hash = "sha256-OyHd9Se7HDjbu8K668Q8/Z+sq83apfqHoKn72N8PBqg=";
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

    hash = "sha256-EdBsKHIF/OuqboASy5S5uaPgxtH1z0MZWJSSn8iBqW8=";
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

    # recheck's optional GraalVM binaries/JAR are prebuilt and not needed for
    # regex safety checks. A failed native child can hang checkSync forever
    # (upstream pi-mcp-adapter#977), including on NixOS.
    rm -rf node_modules/recheck-{jar,linux-*,macos-*,windows-*}

    # Force both entry points to use the bundled pure JS checker, without
    # relying on process-wide environment variables or a native IPC worker.
    substituteInPlace node_modules/recheck/lib/main.js \
      --replace-fail 'process.env.RECHECK_BACKEND||"auto"' '"pure"' \
      --replace-fail 'process.env.RECHECK_SYNC_BACKEND||"synckit"' '"pure"'

    # Fail construction if the native/JAR variants reappear, or if the
    # pinned pure backend can no longer classify safe and unsafe queries.
    if find node_modules -name 'recheck-*' | grep -q .; then
      echo "error: unexpected recheck backend remains installed" >&2
      exit 1
    fi
    RECHECK_BACKEND=native RECHECK_SYNC_BACKEND=synckit \
      RECHECK_BIN=/nonexistent timeout 15s node - <<'JS'
    const { check, checkSync } = require("recheck");
    const params = { attackTimeout: 50, incubationTimeout: 50, timeout: 250 };
    (async () => {
      for (const [query, expected] of [["a|b", "safe"], ["^(a+)+$", "vulnerable"]]) {
        for (const checker of [checkSync, check]) {
          const result = await checker(query, "i", params);
          if (result.status !== expected) {
            throw new Error("Unexpected recheck verdict: " + result.status);
          }
        }
      }
    })().catch(error => {
      console.error(error);
      process.exit(1);
    });
    JS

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
