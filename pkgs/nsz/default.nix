{
  buildPythonApplication,
  lib,
  fetchFromGitHub,
  enlighten,
  pycryptodome,
  zstandard,
  setuptools,
}:
let
  finalAttrs = {
    pname = "nsz";
    version = "5.0.0";

    src = fetchFromGitHub {
      owner = "nicoboss";
      repo = finalAttrs.pname;
      rev = finalAttrs.version;
      hash = "sha256-vYUHbPoE5dCJX1lVTm+3rATCC+nuIcRPD6vPPCsndAs=";
    };

    pyproject = true;

    build-system = [
      setuptools
    ];

    propagatedBuildInputs = [
      enlighten
      pycryptodome
      zstandard
    ];

    doCheck = false;

    meta = with lib; {
      description = "NSZ - Homebrew compatible NSP/XCI compressor/decompressor";
      homepage = "https://github.com/nicoboss/nsz";
      license = licenses.mit;
      maintainers = with maintainers; [ zane ];
      mainProgram = "nsz";
    };
  };
in
buildPythonApplication finalAttrs
