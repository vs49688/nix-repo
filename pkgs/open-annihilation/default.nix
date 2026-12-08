{ stdenv
, stdenvNoCC
, lib
, fetchFromGitHub
, fetchurl
, zlib
, cmake
, sdl3
, freetype
, harfbuzz
, ffmpeg-headless
, dejavu_fonts
, liberation_ttf
, runCommand
, barlow
, noto-fonts-cjk-sans-static
, noto-fonts-monochrome-emoji
, python3
, makeDesktopItem
, copyDesktopItems
}:
let
  bengaliFont = fetchurl {
    url = "https://github.com/notofonts/bengali/releases/download/NotoSansBengali-v3.011/NotoSansBengali-v3.011.zip";
    hash = "sha256-Ksokv3FmXmbDLhSGLuWIV92Liwe2Mh7HyW8xIa1mg7E=";
  };

  boneyardsFonts = runCommand "open-annihilation-boneyards-fonts" { } ''
    install -Dm644 -t "$out/liberation" ${liberation_ttf}/share/fonts/truetype/LiberationSans-*.ttf
    install -m644 "${liberation_ttf}"/share/doc/liberation-*/LICENSE "$out/liberation/"
  '';

  # Supply the full CJK and Bengali faces under the names the game expects.
  # Upstream subsets these faces to keep the release download smaller.
  textFonts = stdenvNoCC.mkDerivation {
    pname = "open-annihilation-text-fonts";
    version = "2.004";

    nativeBuildInputs = [ (python3.withPackages (ps: [ ps.fonttools ])) ];

    dontUnpack = true;
    dontConfigure = true;
    dontBuild = true;

    installPhase = ''
      runHook preInstall

      mkdir -p $out
      install -m644 ${dejavu_fonts}/share/fonts/truetype/DejaVuSans.ttf $out/
      install -m644 ${dejavu_fonts}/share/fonts/truetype/DejaVuSans-Bold.ttf $out/
      install -m644 ${noto-fonts-monochrome-emoji}/share/fonts/noto/NotoEmoji.ttf $out/
      for font in Barlow-{Regular,Medium,SemiBold,Bold} BarlowCondensed-{SemiBold,Bold}; do
        install -m644 "${barlow.src}/fonts/ttf/$font.ttf" "$out/"
      done
      python3 - "$out" "${bengaliFont}" <<'PY'
      import sys
      from pathlib import Path
      from zipfile import ZipFile
      from fontTools.ttLib import TTFont
      output = Path(sys.argv[1])
      TTFont(
          "${noto-fonts-cjk-sans-static}/share/fonts/opentype/noto-cjk/NotoSansCJK-Bold.ttc",
          fontNumber=2,
          recalcTimestamp=False,
      ).save(output / "NotoSansCJKsc-Bold-Endonyms.otf")
      with ZipFile(sys.argv[2]) as archive:
          (output / "NotoSansBengali-Bold-Endonyms.ttf").write_bytes(
              archive.read("NotoSansBengali/hinted/ttf/NotoSansBengali-Bold.ttf")
          )
      PY

      runHook postInstall
    '';
  };
in
stdenv.mkDerivation(finalAttrs: {
  pname = "open-annihilation";
  version = "0.9.6";

  src = fetchFromGitHub {
    owner = "open-annihilation";
    repo = "open-annihilation";
    rev = "v${finalAttrs.version}";
    hash = "sha256-VSg2rE1VXpEKL0zDSbCWk+IN9iio3/pvagAPeF8uTIQ=";
  };

  nativeBuildInputs = [
    cmake
    copyDesktopItems
    python3
  ];

  buildInputs = [
    zlib
    sdl3
    ffmpeg-headless
    freetype
    harfbuzz
  ];

  # The fonts cmake/OaTextFonts.cmake copies beside the game.
  cmakeFlags = [
    "-DOA_SELF_UPDATE=OFF"
    "-DOA_SCREEN_READER=OFF"
    "-DOA_PACKAGER_NAME=Nix"
    "-DOA_FONTS_DIR=${boneyardsFonts}"
    "-DOA_TEXT_FONTS_DIR=${textFonts}"
  ];

  buildFlags = [
    "oa-game"
    "oa-tool"
  ];

  # There's no CMake install configured
  installPhase = ''
    runHook preInstall

    install -Dm755 oa-tool $out/bin/oa-tool
    install -Dm755 open-annihilation $out/bin/open-annihilation
    install -Dm644 ${finalAttrs.src}/branding/open-annihilation-256.png $out/share/icons/hicolor/256x256/apps/open-annihilation.png
    # CMake assembles these runtime assets beside the game executable.
    cp -r fonts registries brains languages boneyards coreprime.ccx $out/bin/

    runHook postInstall
  '';

  desktopItems = [
    (makeDesktopItem {
      name = "open-annihilation";
      exec = "open-annihilation";
      icon = "open-annihilation";
      desktopName = "Open Annihilation";
      categories = [ "Game" "StrategyGame" ];
      comment = finalAttrs.meta.description;
    })
  ];

  meta = with lib; {
    description = "Open Source port of the Total Annihilation & TA: Kingdoms engines";
    homepage = "https://coreprime.net/";
    platforms = platforms.linux; # Darwin untested
    license = licenses.gpl3Plus;
  };
})
