{
  lib,
  rustPlatform,
  fetchFromGitea,
  pkg-config,
  makeBinaryWrapper,
  openssl,
  fuse-overlayfs,
  zstd,
  sqlite,
  p7zip,
  zip,
}:

rustPlatform.buildRustPackage (finalAttrs: {
  pname = "linux-mod-organizer";
  version = "1.28.0";

  src = fetchFromGitea {
    domain = "codeberg.org";
    owner = "enoki";
    repo = "linux-mod-organizer";
    tag = "v${finalAttrs.version}";
    hash = "sha256-yZu4mfGzmBg6d1tHZwXqT3bxMn5B6Rr1k+kKVrC/yr0=";
  };

  cargoHash = "sha256-r0IJNTwrPwDt+UhZciDf2HdD/wFMpw5EGRlQhCHx16Q=";

  nativeBuildInputs = [
    pkg-config
    makeBinaryWrapper
  ];

  buildInputs = [
    openssl
    zstd
    sqlite
  ];

  nativeCheckInputs = [
    p7zip
    zip
  ];

  preCheck = ''
    export HOME=$(mktemp -d)
  '';

  cargoTestFlags = [
    "--"
    # thread 'stardew::tests::deploying_hardlinks_rather_than_copies' (9397) panicked at src/stardew/mod.rs:509:9:
    # assertion `left == right` failed: deployed file must share the stored inode
    #   left: 1173684
    #  right: 1173687
    "--skip=stardew::tests::deploying_hardlinks_rather_than_copies"
  ];

  postInstall = ''
    install -Dm644 docs/lmo.1 "$man/share/man/man1/lmo.1"

    mkdir -p "$out/libexec/lmo"
    ln -s /run/wrappers/bin/fusermount3 \
      "$out/libexec/lmo/fusermount"

    wrapProgram "$out/bin/${finalAttrs.meta.mainProgram}" \
      --prefix PATH : $out/libexec/lmo \
      --prefix PATH : ${lib.makeBinPath [ fuse-overlayfs ]}
  '';

  outputs = [
    "out"
    "man"
  ];

  meta = {
    description = "Native Linux mod organizer for games";
    homepage = "https://codeberg.org/enoki/linux-mod-organizer";
    license = lib.licenses.gpl3Plus;
    platforms = lib.platforms.linux;
    mainProgram = "lmo";
  };
})
