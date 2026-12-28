{
  stdenv,
  fetchFromGitHub,
  applyPatches,
  lib,
  cmake,
  openssl,
  vulkan-headers,
  vulkan-loader,
  vulkan-tools,
  glslang,
  shaderc,
  lame,
}:
let
  # This frontend revision adds Ogg/Opus and WebM/Opus decoding to audio.cpp v0.9.8.
  serverFrontends = applyPatches {
    src = fetchFromGitHub {
      owner = "0xShug0";
      repo = "audio.cpp-server-frontends";
      rev = "199df647935a56cf39eafa3d53d789ecb463f59d";
      hash = "sha256-SemrxNYW2V/NvDh/nlsiiXMfy5cwXVJRv96JlQynFtQ=";
    };
    # Let the core server handle PCM streaming when the MP3 encoder is enabled.
    postPatch = ''
      substituteInPlace modules/mp3_encode.cpp \
        --replace-fail 'return response_format == "wav" ||' 'return response_format == "pcm" || response_format == "wav" ||'
    '';
  };
in
stdenv.mkDerivation (finalAttrs: {
  pname = "audio.cpp";
  version = "0.9.8";

  src = fetchFromGitHub {
    owner = "0xShug0";
    repo = "audio.cpp";
    tag = "v${finalAttrs.version}";
    hash = "sha256-6eFYd7R29JZgyVn8qs7e8WkLgzrVX5aTFfgedFA8psk=";
  };

  nativeBuildInputs = [
    cmake
  ];

  buildInputs = [
    openssl

    vulkan-headers
    vulkan-loader
    vulkan-tools
    glslang
    shaderc
    lame
  ];

  cmakeFlags = [
    "-DAUDIOCPP_MODEL_SET=full"
    (lib.cmakeBool "ENGINE_ENABLE_VULKAN" true)
    (lib.cmakeBool "AUDIOCPP_DEPLOYMENT_BUILD" true)
    (lib.cmakeBool "AUDIOCPP_USE_SYSTEM_OPENSSL" true)
    (lib.cmakeBool "AUDIOCPP_BUILD_NATIVE_MODEL_MANAGER" true)
    (lib.cmakeBool "AUDIOCPP_BUILD_SERVER_FRONTENDS" true)
    "-DAUDIOCPP_SERVER_FRONTENDS_DIR=${serverFrontends}"
    "-DAUDIOCPP_SERVER_FRONTEND_MODULES=audio_decode;mp3_encode"
    (lib.cmakeBool "ENGINE_ENABLE_NATIVE_CPU" false)
    (lib.cmakeBool "ENGINE_ENABLE_CPU_ALL_VARIANTS" true)
    (lib.cmakeBool "ENGINE_BUILD_EXAMPLES" false)
    (lib.cmakeBool "ENGINE_BUILD_TESTS" false)
    (lib.cmakeBool "ENGINE_BUILD_MODEL_TESTS" false)
    (lib.cmakeBool "ENGINE_BUILD_WARMBENCH" false)
  ];

  installPhase = ''
    runHook preInstall

    mkdir -p $out/bin

    cp bin/* $out/bin

    runHook postInstall
  '';

  meta = with lib; {
    description = "A high-performance C++ audio inference framework";
    homepage = "https://github.com/0xShug0/audio.cpp";
    license = licenses.mit;
    platforms = platforms.unix;
    mainProgram = "audiocpp_cli";
  };
})
