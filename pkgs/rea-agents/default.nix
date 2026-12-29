{
  lib,
  buildNpmPackage,
  fetchFromGitHub,
  nix-update-script,
  nodejs_24,
  typescript,
}:

buildNpmPackage (finalAttrs: {
  pname = "rea-agents";
  version = "7.0.0";

  src = fetchFromGitHub {
    owner = "morluto";
    repo = "rea";
    tag = "rea-agents-${finalAttrs.version}";
    hash = "sha256-+DA+CxBJEP01art536xBq9KLHjry7EulyO2Y1nPtB1k=";
  };

  npmDepsHash = "sha256-byW3BYgr6QA34y3ohF+fACw9cmPDImS1JrebCbfT2oA=";

  # The source verifier uses the TypeScript transform mode removed in Node.js 26.
  nodejs = nodejs_24;

  # Use the Nix compiler even inside npm, which prepends node_modules/.bin to PATH.
  buildPhase = ''
    runHook preBuild
    cp package.json package.json.orig
    substituteInPlace package.json \
      --replace-fail 'node scripts/run-typescript.mjs -p tsconfig.build.json' \
                     '${typescript}/bin/tsc -p tsconfig.build.json'
    npm run metadata:check
    npm run compile
    npm run artifacts:skills
    mv package.json.orig package.json
    runHook postBuild
  '';

  # Skip install-time downloads (including the optional Frida binding).
  npmFlags = [ "--ignore-scripts" ];

  passthru.updateScript = nix-update-script {
    extraArgs = [
      "--version-regex"
      "rea-agents-(.*)"
      "--flake"
    ];
  };

  meta = with lib; {
    description = "MCP server and CLI for reverse engineering binaries, applications and runtime behaviour";
    homepage = "https://rea.tools";
    license = licenses.mit;
    maintainers = with maintainers; [ zane ];
    mainProgram = "rea";
    platforms = platforms.linux;
  };
})
