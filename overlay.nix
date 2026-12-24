{
  asFlake ? false,
}:
(
  self: super:
  let
    gogLinuxInstaller = self.callPackage (
      { runCommand, gogextract }:
      { src }:
      runCommand "${src.name}-data.zip" { } ''
        ${gogextract}/bin/gogextract ${src} .
        mv data.zip $out
        # LANG=en_US.UTF-8 ''${unzip}/bin/unzip -qq -d $out data.zip
      ''
    ) { };

    xash3d-fwgs = super.callPackage ./pkgs/xash3d-fwgs { };

    ##
    # nixpkgs' patchelf is 0.19.2, which corrupts binaries with 2 MiB-aligned
    # segments when auto-patchelf sets the interpreter and then the RPATH. Hand the
    # patched one to the packages that need it instead of overlaying it globally,
    # which would give every patchelf user a new derivation and a rebuild.
    # https://github.com/NixOS/patchelf/pull/672
    ##
    patchelf-fixed = super.patchelf.overrideAttrs (
      finalAttrs: previousAttrs: {
        version = "0.19.3";

        src = super.fetchurl {
          url = "https://github.com/NixOS/patchelf/releases/download/${finalAttrs.version}/patchelf-${finalAttrs.version}.tar.bz2";
          hash = "sha256-INviPp28StdpB4qGetACwEKXoGn/k8lftyJC3VXU3W8=";
        };
      }
    );
  in
  (
    {
      aaxm4bfix = super.callPackage ./pkgs/aaxm4bfix { };

      awesfx = super.callPackage ./pkgs/awesfx { };

      big4f = super.callPackage ./pkgs/big4f { };

      crocutils = super.callPackage ./pkgs/crocutils { };

      croc-lotg = super.callPackage ./pkgs/croc-lotg { };

      extract-drs = super.callPackage ./pkgs/extract-drs { };

      extract-glb = super.callPackage ./pkgs/extract-glb { };

      pimidid = super.callPackage ./pkgs/pimidid { };

      pi-lsp-extension = super.callPackage ./pkgs/pi-lsp-extension { };

      pi-subagents = super.callPackage ./pkgs/pi-subagents { };

      pi-coding-agent = super.callPackage ./pkgs/pi-coding-agent {
        pi-coding-agent = super.pi-coding-agent;
      };

      pi-codex-compact = super.callPackage ./pkgs/pi-codex-compact { };

      pi-mcp-adapter = super.callPackage ./pkgs/pi-mcp-adapter { };

      ms-vscode-vs-keybindings = super.callPackage ./pkgs/vscode-extensions/ms-vscode.vs-keybindings { };

      linux-mod-organizer = super.callPackage ./pkgs/linux-mod-organizer { };

      mailpump = super.callPackage ./pkgs/mailpump { };

      mangostwo-server = super.callPackage ./pkgs/mangostwo-server { };

      mangostwo-database = super.callPackage ./pkgs/mangostwo-database { };

      offzip = super.callPackage ./pkgs/offzip { };

      _010editor = super.callPackage ./pkgs/010editor { };

      vgmtrans = super.libsForQt5.callPackage ./pkgs/vgmtrans { };

      wine-globalroot = super.callPackage ./pkgs/wine-globalroot { };

      raftools = super.callPackage ./pkgs/raftools { };

      unifi-backup-decrypt = super.callPackage ./pkgs/unifi-backup-decrypt { };

      hg659-voip-password = super.callPackage ./pkgs/hg659-voip-password { };

      solar2 = self.callPackage ./pkgs/solar2 { };

      supermeatboy = super.callPackage ./pkgs/supermeatboy { };

      helltaker = super.callPackage ./pkgs/helltaker { patchelf = patchelf-fixed; };

      halflife-asset-manager = super.libsForQt5.callPackage ./pkgs/halflife-asset-manager { };

      xash-admin = super.callPackage ./pkgs/xash-admin { };

      xash3d-fwgs-full = xash3d-fwgs.withGames (g: [
        g.valve
        g.valve_hd
        g.bshift
        g.bshift_hd
        g.dmc
        g.gearbox
        g.gearbox_hd
      ]);

      jack-editor = super.libsForQt5.callPackage ./pkgs/jack-editor { };

      rom-parser = super.callPackage ./pkgs/rom-parser { };

      rea-agents = super.callPackage ./pkgs/rea-agents { };
      kuna = super.callPackage ./pkgs/kuna { };

      xboomer = super.callPackage ./pkgs/xboomer { };

      redbean = super.callPackage ./pkgs/redbean { };

      umskt = super.callPackage ./pkgs/umskt { };

      gogextract = super.python3Packages.callPackage ./pkgs/gogextract { };

      mingw-w64-cc = super.callPackage ./pkgs/mingwcc {
        mingwPkgs = super.pkgsCross.mingw-msvcrt-x86_64;
      };

      mingw32-cc = super.callPackage ./pkgs/mingwcc { mingwPkgs = super.pkgsCross.mingw-msvcrt-i686; };

      ffmpeg-for-navidrome = super.callPackage ./pkgs/ffmpeg-for-navidrome { };

      epsonscan2-v850 = super.callPackage ./pkgs/epsonscan2-v850 { };

      gnupg-1_4 = super.callPackage ./pkgs/gnupg-1_4 { };

      audio-cpp = super.callPackage ./pkgs/audio-cpp { };

      openidea = super.callPackage ./pkgs/openidea { };

      ##
      # NX
      ##
      nsz = super.python3Packages.callPackage ./pkgs/nsz { };

      nstool = super.callPackage ./pkgs/nstool { };

      dedbae = super.callPackage ./pkgs/dedbae { };

      ##
      # Fonts
      ##
      apple-new-york-font = super.callPackage ./pkgs/apple-new-york-font { };

      apple-sf-compact-font = super.callPackage ./pkgs/apple-sf-compact-font { };

      apple-sf-mono-font = super.callPackage ./pkgs/apple-sf-mono-font { };

      apple-sf-pro-font = super.callPackage ./pkgs/apple-sf-pro-font { };

      aptos-font = super.callPackage ./pkgs/aptos-font { };

      ##
      # Darwin
      ##
      hammerspoon-bin = super.callPackage ./pkgs/hammerspoon-bin { };

      openmtp-bin = super.callPackage ./pkgs/openmtp-bin { };
    }
    // (super.lib.optionalAttrs (!asFlake) {
      inherit xash3d-fwgs;

      navidrome-mbz = throw "navidrome-mbz has been removed, use navidrome instead";

      linearmouse-bin = throw "linearmouse-bin has been removed, use nix-darwin with Brew";

      scroll-reverser-bin = throw "scroll-reverser-bin has been removed, use nix-darwin with Brew";

      ##
      # Package sets, can't be used in flake packages.*
      ##
      zane-scripts = super.callPackages ./pkgs/zane-scripts { };
    })
    // (super.lib.optionalAttrs
      (super.stdenv.targetPlatform.isx86 && super.stdenv.targetPlatform.isLinux)
      {
        x3-terran-war-pack = super.pkgsi686Linux.callPackage ./pkgs/x3-terran-war-pack {
          inherit gogLinuxInstaller;
        };
      }
    )
  )
)
