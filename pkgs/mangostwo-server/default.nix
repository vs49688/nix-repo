{ stdenv
, lib
, fetchFromGitHub
, cmake
, pkg-config
, libmysqlclient
, bzip2
, zlib
, openssl
, readline
}:
stdenv.mkDerivation(finalAttrs: {
  pname   = "mangostwo";
  version = "22.04.247";

  src = fetchFromGitHub {
    owner           = finalAttrs.pname;
    repo            = "server";
    rev             = "v${finalAttrs.version}";
    fetchSubmodules = true;
    hash            = "sha256-WgG4xJWPxIuZK7804Cbf+cDGuJdH4ghm3u++J1mxdY8=";
  };

  nativeBuildInputs = [
    cmake
    pkg-config
  ];

  buildInputs = [
    libmysqlclient
    bzip2
    zlib
    openssl
    readline
  ];

  cmakeFlags = [
    (lib.cmakeBool "BUILD_MANGOSD" true)
    (lib.cmakeBool "BUILD_REALMD" true)
    (lib.cmakeBool "BUILD_TOOLS" true)
    (lib.cmakeBool "SOAP" true)
    (lib.cmakeBool "SCRIPT_LIB_ELUNA" false) # FIXME: attempts to download lua
    (lib.cmakeBool "SCRIPT_LIB_SD3" true)
    (lib.cmakeBool "CMAKE_SKIP_BUILD_RPATH" true)
    (lib.cmakeBool "WITHOUT_GIT" true)
  ];

  meta = with lib; {
    description = "Mangos TWO is a server for World of Warcraft: Wrath of The Lich king";
    homepage    = "https://www.getmangos.eu/bug-tracker/mangos-two/";
    platforms   = platforms.all;
    license     = licenses.gpl2Plus;
    maintainers = with maintainers; [ zane ];
  };
})
