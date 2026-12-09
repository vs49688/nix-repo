{
  lib,
  stdenvNoCC,
  fetchurl,
}:

let
  npmTarball =
    scope: name: version: hash:
    fetchurl {
      url = "https://registry.npmjs.org/${
        lib.optionalString (scope != "") "@${scope}/"
      }${name}/-/${name}-${version}.tgz";
      inherit hash;
    };
in
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "pi-codex-compact";
  version = "0.56.11";

  src =
    npmTarball "narumitw" finalAttrs.pname finalAttrs.version
      "sha256-cZFZn1tX4pkgtmrM7g1wX7AjazYIOlt96uGU50mjgJo=";

  patches = [
    ./public-openai-compaction.patch
    ./request-timeout.patch
  ];
  dontBuild = true;

  installPhase = ''
    runHook preInstall

    mkdir -p "$out"
    cp -r . "$out"

    # Pi supplies the host peers. Install the pinned runtime dependencies next
    # to the extension so the local package loader can resolve them.
    installDependency() {
      local destination="$out/node_modules/$1"
      mkdir -p "$destination"
      tar -xzf "$2" --strip-components=1 -C "$destination"
    }

    installDependency @narumitw/pi-tui-kit ${
      npmTarball "narumitw" "pi-tui-kit" "0.75.0" "sha256-NMIwqX0hrJPqFrbdyZa3WRXJdy+cATp1xdtDoljZ4KE="
    }
    installDependency diff ${
      npmTarball "" "diff" "9.0.0" "sha256-uJi/I8lVlGB1duJd3UAT8dUe0OhiqvBzKBWDDIeztY8="
    }
    installDependency grok-mermaid ${
      npmTarball "" "grok-mermaid" "0.2.3" "sha256-QdAgY/UyYf6GmsttoLAYONbs4JXXOnBjZFzgRC8NjIg="
    }
    installDependency highlight.js ${
      npmTarball "" "highlight.js" "11.12.0" "sha256-rMv6qrdFCIYJtO6ivcoq1i8fHdJzBOD432XP4P4EIUM="
    }

    runHook postInstall
  '';

  meta = {
    description = "Pi extension for on-demand compaction on public OpenAI Responses";
    homepage = "https://github.com/narumiruna/pi-extensions/tree/main/packages/pi-codex-compact";
    license = lib.licenses.mit;
    maintainers = with lib.maintainers; [ zane ];
  };
})
