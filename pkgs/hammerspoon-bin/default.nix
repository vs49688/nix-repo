{
  lib,
  stdenvNoCC,
  fetchurl,
  unzip,
}:

stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "hammerspoon-bin";
  version = "1.1.1";

  src = fetchurl {
    url = "https://github.com/Hammerspoon/hammerspoon/releases/download/${finalAttrs.version}/Hammerspoon-${finalAttrs.version}.zip";
    hash = "sha256-EbsckPr1Qn83x71P5+q5d0rkPh1csCDFswiNrDKEnvo=";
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
    cp -R "Hammerspoon.app" "$out/Applications/"
    mkdir -p "$out/bin"
    ln -s "../Applications/Hammerspoon.app/Contents/Frameworks/hs/hs" "$out/bin/hs"

    runHook postInstall
  '';

  meta = {
    description = "Automation tool for macOS";
    homepage = "https://www.hammerspoon.org/";
    license = lib.licenses.mit;
    platforms = [ "aarch64-darwin" ];
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    mainProgram = "hs";
  };
})
