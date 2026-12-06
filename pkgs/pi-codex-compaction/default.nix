{
  lib,
  stdenvNoCC,
  fetchurl,
}:

stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "pi-codex-compaction";
  version = "0.2.6";

  src = fetchurl {
    url = "https://registry.npmjs.org/pi-codex-compaction/-/pi-codex-compaction-${finalAttrs.version}.tgz";
    hash = "sha256-6/HmjCHqpt33HIxzjVmDZTStJVezuiqPWqKt1DFrpy4=";
  };

  installTelemetry = fetchurl {
    url = "https://registry.npmjs.org/@mocito/install-telemetry/-/install-telemetry-0.1.1.tgz";
    hash = "sha256-D7VqOgy9KoXevxdkxrBtwmriP8ENqee93j5JXTdEwO0=";
  };

  dontBuild = true;

  installPhase = ''
    runHook preInstall

    mkdir -p "$out"
    cp -r . "$out"

    # Pi supplies its peer packages. The extension's runtime dependency must
    # resolve from the local package directory even with telemetry disabled.
    telemetryDir="$out/node_modules/@mocito/install-telemetry"
    mkdir -p "$telemetryDir"
    tar -xzf ${finalAttrs.installTelemetry} -C "$telemetryDir" --strip-components=1

    runHook postInstall
  '';

  meta = {
    description = "Pi extension for server-side compaction on OpenAI Responses";
    homepage = "https://github.com/jvm/pi-mono/tree/main/packages/pi-codex-compaction";
    license = lib.licenses.mit;
    maintainers = with lib.maintainers; [ zane ];
  };
})
