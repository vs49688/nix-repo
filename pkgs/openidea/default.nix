{
  lib,
  rustPlatform,
  fetchFromGitHub,
  fetchPnpmDeps,
  pnpmConfigHook,
  pnpm_11,
  nodejs_22,
  pkg-config,
  jq,
  makeDesktopItem,
  copyDesktopItems,
  wrapGAppsHook3,
  glib-networking,
  gtk3,
  webkitgtk_4_1,
  libayatana-appindicator,
  librsvg,
  xdotool,
  aws-lc,
  dbus,
  sqlite,
  openssl,
  cmake,
}:

rustPlatform.buildRustPackage (finalAttrs: {
  pname = "openidea";
  version = "0.1.61";

  src = fetchFromGitHub {
    owner = "l0ng-ai";
    repo = "openidea";
    tag = "v${finalAttrs.version}";
    hash = "sha256-niwyAH1VJkyucsLmUufeRmviHWRjipjtcMHkzz09wJI=";
  };

  cargoHash = "sha256-G9qQzTw/EZd1j8DaycmxaYv7EqqBoK0orcLl86wcnSQ=";
  pnpmDeps = fetchPnpmDeps {
    inherit (finalAttrs) pname version src;
    pnpm = pnpm_11;
    fetcherVersion = 5;
    hash = "sha256-j9pHhCP/404NhFK0ciqKCftw43zEG5+ClcIrouSsu/E=";
  };

  nativeBuildInputs = [
    pnpm_11
    pnpmConfigHook
    nodejs_22
    pkg-config
    jq
    copyDesktopItems
    wrapGAppsHook3
    cmake
  ];

  buildInputs = [
    glib-networking
    gtk3
    webkitgtk_4_1
    libayatana-appindicator
    librsvg
    xdotool
    aws-lc
    dbus
    sqlite
    openssl
  ];

  dontUseCmakeConfigure = true;
  postPatch = ''
    config=src-tauri/tauri.conf.json
    jq '.plugins.updater.endpoints = [] | .bundle.createUpdaterArtifacts = false' "$config" > "$config.tmp"
    mv "$config.tmp" "$config"
  '';

  preBuild = "pnpm exec vite build && node scripts/check-webkit.ts";
  cargoBuildFlags = [
    "-p"
    "openidea"
    "--bin"
    "openidea"
    "--features"
    "tauri/custom-protocol"
  ];

  # The desktop integration tests need a graphical session.
  doCheck = false;

  postInstall = ''
    for size in 32 128; do
      install -Dm644 "src-tauri/icons/''${size}x''${size}.png" \
        "$out/share/icons/hicolor/''${size}x''${size}/apps/openidea.png"
    done
  '';

  desktopItems = [
    (makeDesktopItem {
      name = "openidea";
      desktopName = "OpenIDEA";
      exec = "openidea %F";
      icon = "openidea";
      categories = [
        "Development"
        "IDE"
      ];
    })
  ];

  meta = {
    description = "Open-source integrated development environment";
    homepage = "https://github.com/l0ng-ai/openidea";
    license = lib.licenses.asl20;
    mainProgram = "openidea";
    platforms = [
      "x86_64-linux"
      "aarch64-linux"
    ];
  };
})
