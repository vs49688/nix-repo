{
  lib,
  stdenvNoCC,
  fetchurl,
  unzip,
}:

stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "openmtp-bin";
  version = "3.3.0";

  src = fetchurl {
    url = "https://github.com/ganeshrvel/openmtp/releases/download/v${finalAttrs.version}/openmtp-${finalAttrs.version}-mac-arm64.zip";
    hash = "sha256-ccjqmn76Cjm/RD5W95qIwrIGjZDWFHYdwnWEgW0fZO4=";
  };

  nativeBuildInputs = [ unzip ];

  sourceRoot = ".";
  dontConfigure = true;
  dontBuild = true;
  # Preserve the upstream signature on the app bundle.
  dontFixup = true;

  installPhase = ''
    runHook preInstall

    mkdir -p "$out/Applications"
    cp -R "OpenMTP.app" "$out/Applications/"

    runHook postInstall
  '';

  meta = {
    description = "Android file transfer application for macOS";
    homepage = "https://openmtp.ganeshrvel.com/";
    license = lib.licenses.mit;
    platforms = [ "aarch64-darwin" ];
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
  };
})
