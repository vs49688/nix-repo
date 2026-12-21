{
  lib,
  stdenv,
  fetchFromGitHub,
}:
stdenv.mkDerivation(finalAttrs: {
  pname = "big4f";
  version = "0.4";

  src = fetchFromGitHub {
    owner = "withmorten";
    repo = "big4f";
    tag = "v${finalAttrs.version}";
    hash = "sha256-Py4BW/h7zB8/05/jXM1LPIm/ST8p0AI/s6n6+iZbcE8=";
  };

  buildPhase = ''
    runHook preBuild
    $CC -o big4f main.c bigfile.c util.c
    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall
    install -Dm755 big4f "$out/bin/big4f"
    runHook postInstall
  '';

  meta = with lib; {
    description = "Command-line packer and unpacker for EA's BIG file format";
    homepage = "https://github.com/withmorten/big4f";
    license = null;
    maintainers = with maintainers; [ zane ];
    mainProgram = "big4f";
    platforms = platforms.unix;
  };
})
