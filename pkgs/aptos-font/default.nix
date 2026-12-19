{
  stdenvNoCC,
  lib,
  fetchzip
}:
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "aptos-font";
  version = "4.40";

  src = fetchzip {
    url = "https://download.microsoft.com/download/8/6/0/860a94fa-7feb-44ef-ac79-c072d9113d69/Microsoft%20Aptos%20Fonts.zip";
    stripRoot = false;
    hash = "sha256-jkYOP5upe+zMnuQtDLCAcaG1ocbx1iHm1ygW9pqGTig=";
  };

  dontBuild = true;

  installPhase = ''
    runHook preInstall

    install -Dm644 Aptos-*.ttf -t $out/share/fonts/truetype/microsoft/aptos

    runHook postInstall
  '';

  meta = with lib; {
    description = "Microsoft Aptos fonts for local installation for use in applications that do not have access to the Office Font Service";
    homepage = "https://www.microsoft.com/en-us/download/details.aspx?id=106087";
    platforms = platforms.all;
    license = licenses.unfree;
  };
})
