{
  stdenv,
  fetchFromGitHub,
  cmake,
}:
stdenv.mkDerivation (finalAttrs: {
  pname = "metamod-fwgs";
  version = "unstable-2026-04-29-0";

  src = fetchFromGitHub {
    owner = "vs49688";
    repo = "metamod-fwgs";
    rev = "a989df6dc3619ec9433ff27c7afc6bba9d0267e4";
    hash = "sha256-6asJAxzCwOXLT+cqlglG63RbbKZ38z32sNVGnFdy85Q=";
    fetchSubmodules = true;
    deepClone = true;

    postFetch = ''
      pushd $out
      git rev-list --count HEAD > GIT_COMMIT_COUNT
      git log HEAD -1 --format=%h > GIT_COMMIT_SHA
      git log HEAD -1 --format=%ad --date='format:%b %d %Y' > GIT_COMMIT_DATE
      git log HEAD -1 --format=%ad --date='format:%H:%M:%S' > GIT_COMMIT_TIME
      rm -rf .git
      popd
    '';
  };

  preConfigure = ''
    cmakeFlagsArray+=(-DAPP_COMMIT_COUNT="$(cat ${finalAttrs.src}/GIT_COMMIT_COUNT)")
    cmakeFlagsArray+=(-DAPP_COMMIT_SHA="$(cat ${finalAttrs.src}/GIT_COMMIT_SHA)")
    cmakeFlagsArray+=(-DAPP_COMMIT_DATE="$(cat ${finalAttrs.src}/GIT_COMMIT_DATE)")
    cmakeFlagsArray+=(-DAPP_COMMIT_TIME="$(cat ${finalAttrs.src}/GIT_COMMIT_TIME)")
  '';

  nativeBuildInputs = [
    cmake
  ];
})
