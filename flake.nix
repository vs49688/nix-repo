{
  inputs = rec {
    nixpkgs.url = "nixpkgs";
    nixpkgs-nixos.url = "nixpkgs/nixos-unstable";

    nixpkgs-cadance = nixpkgs-nixos;

    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs-nixos";
    };

    impermanence = {
      url = "github:nix-community/impermanence";
      inputs.nixpkgs.follows = "";
      inputs.home-manager.follows = "";
    };

    sops-nix.url = "github:Mic92/sops-nix";
    sops-nix.inputs.nixpkgs.follows = "nixpkgs";

    niks3.url = "github:Mic92/niks3";
    niks3.inputs.nixpkgs.follows = "nixpkgs-cadance";

    nixos-hardware.url = "github:NixOS/nixos-hardware/master";
    nixos-hardware.inputs.nixpkgs.follows = "nixpkgs-nixos";

    nixos-apple-silicon.url = "github:nix-community/nixos-apple-silicon";
    nixos-apple-silicon.inputs.nixpkgs.follows = "nixpkgs-nixos";

    nix-darwin.url = "github:nix-darwin/nix-darwin";
    nix-darwin.inputs.nixpkgs.follows = "nixpkgs";

    # Just after v0.43.0, they forgot to update the version
    docspell.url = "github:eikek/docspell?ref=92160c68726211052e85591ab5e6f783aa5d76b6";
    docspell.inputs.nixpkgs.follows = "nixpkgs-nixos";
    # Because they're not pinning it and I don't want _another_ nixpkgs version.
    docspell.inputs.devshell-tools = {
      url = "github:eikek/devshell-tools";
      inputs.nixpkgs.follows = "nixpkgs-nixos";
    };
  };

  outputs =
    { self, nixpkgs, ... }:
    let
      flakeVersion = "${self.lastModifiedDate}-${
        if (self ? shortRev) then self.shortRev else self.dirtyShortRev
      }";

      overlayPackages =
        overlay: pkgs:
        let
          tmpPkgs = (overlay tmpPkgs pkgs);
          packageNames = builtins.attrNames tmpPkgs;
          packageSet = builtins.listToAttrs (
            map (u: {
              name = u;
              value = pkgs.${u};
            }) packageNames
          );
        in
        packageSet;

      mkNixpkgs =
        { system }:
        import self.inputs.nixpkgs {
          inherit system;
          overlays = [
            self.overlays.default
            self.overlays.mongodb
          ];
          config = {
            allowUnfree = true;

            # See modules/base/default.nix -- helltaker and X3 need GTK2 for
            # proprietary plugins and config GUIs that cannot migrate.
            problems.handlers."gtk+".broken = "warn";
          };
        };
    in
    {
      overlays = {
        default = final: prev: ((import ./overlay.nix { }) final prev);
        mongodb = import ./mongodb/overlay.nix;
      };

      nixosModules = {
        default = { pkgs, ... }: {
          imports = import ./modules/public.nix;
          nixpkgs.overlays = [ self.overlays.default ];
        };

        settings = import ./modules/settings;

        base = import ./modules/base;

        nixos-base = import ./modules/nixos-base.nix;

        gui6 = import ./modules/gui6.nix;

        devmachine = import ./modules/devmachine;

        ssh-totp = import ./modules/ssh-totp.nix;

        postgres-ensure-roles = import ./modules/postgres-ensure-roles.nix;

        sops = import ./modules/sops.nix;
      };

      packages =
        let
          mkFlakePackages =
            { pkgs }:
            (overlayPackages (import ./overlay.nix { asFlake = true; }) pkgs)
            // (overlayPackages self.overlays.mongodb pkgs);

          mkPackages =
            { system }:
            let
              pkgs = mkNixpkgs { inherit system; };
            in
            nixpkgs.lib.filterAttrs (name: pkg: nixpkgs.lib.meta.availableOn pkgs.stdenv.hostPlatform pkg)
              (mkFlakePackages {
                inherit pkgs;
              });

        in
        {
          x86_64-linux = (mkPackages { system = "x86_64-linux"; }) // {
            cadance-caddy = self.nixosConfigurations.CADANCE.config.services.caddy.package;
          };

          aarch64-linux = mkPackages { system = "aarch64-linux"; };
          aarch64-darwin = mkPackages { system = "aarch64-darwin"; };
        };

      legacyPackages.x86_64-linux =
        let
          pkgs = self.inputs.nixpkgs.legacyPackages.x86_64-linux;
        in
        {
          xash3d-fwgs = pkgs.callPackage ./pkgs/xash3d-fwgs { };
        };

      containers =
        let
          pkgs = mkNixpkgs { system = "x86_64-linux"; };
        in
        pkgs.callPackage ./containers {
          inherit flakeVersion;

          imagePrefix = "ghcr.io/vs49688";
        };

      lib = import ./lib { inherit self; };

      ##
      # Base NixOS Configurations
      # 1. These are extended by my personal configuration.
      # 2. Don't expect them to work without it.
      ##
      nixosConfigurations =
        let
          baseSystem = self.outputs.lib.mkSystem { };
        in
        {
          AVALON = baseSystem.extendModules {
            modules = [
              ./hosts/avalon
            ];
          };

          CADANCE =
            let
              baseSystem = self.outputs.lib.mkSystem {
                nixpkgs = self.inputs.nixpkgs-cadance;
              };
            in
            baseSystem.extendModules {
              modules = [
                ./hosts/cadance
                self.inputs.niks3.nixosModules.niks3
                (import ./modules/cadance/docspell.nix {
                  docspell = self.inputs.docspell;
                })
              ];
            };

          CAPRICA = baseSystem.extendModules {
            modules = [
              ./hosts/caprica
              ./modules/personal.nix
            ];
          };

          MORNINGSTAR = baseSystem.extendModules {
            modules = [
              ./hosts/morningstar
              ./modules/personal.nix
            ];
          };

          TWILYSPARKLE = baseSystem.extendModules {
            modules = [
              self.inputs.nixos-hardware.nixosModules.dell-xps-15-9550-nvidia
              ./hosts/twilysparkle
              ./modules/personal.nix
            ];
          };

          ZAIR = baseSystem.extendModules {
            modules = [
              self.inputs.nixos-apple-silicon.nixosModules.default
              ./hosts/zair
              ./modules/personal.nix
            ];
          };

          ANGELUS = baseSystem.extendModules {
            modules = [
              self.inputs.nixos-apple-silicon.nixosModules.default
              ./hosts/angelus
              ./modules/personal.nix
            ];
          };
        };

      systems = builtins.mapAttrs (k: v: v.config.system.build.toplevel) self.outputs.nixosConfigurations;

      ##
      # The machine-checkable part of the agent configuration. Text only, so it is
      # defined for one system: an aarch64-darwin check would need a darwin builder
      # to run it, and nothing about it depends on the platform.
      ##
      checks.x86_64-linux.agent-docs =
        let
          pkgs = self.inputs.nixpkgs.legacyPackages.x86_64-linux;
        in
        pkgs.runCommandLocal "check-agent-docs"
          {
            nativeBuildInputs = [ pkgs.python3 ];
          }
          ''
            python3 ${./lib/check-agent-docs.py} ${./modules/home/pi}
            touch $out
          '';

      ##
      # What the litellm proxy actually sends upstream, in the deployment shapes
      # the AI module generates: parameters it must drop, thinking it must pass
      # through, caching it must translate, and endpoints it must not rewrite.
      # Built against the same nixpkgs CADANCE runs, so a litellm bump that
      # changes any of it fails here rather than in a session.
      ##
      checks.x86_64-linux.litellm-proxy-contract =
        let
          pkgs = self.inputs.nixpkgs-cadance.legacyPackages.x86_64-linux;
        in
        pkgs.runCommandLocal "check-litellm-proxy-contract"
          {
            nativeBuildInputs = [
              pkgs.python3
              pkgs.litellm
            ];
          }
          ''
            python3 ${./modules/cadance/ai/tests/proxy-contract.py} --litellm ${pkgs.litellm}/bin/litellm
            touch $out
          '';

      checks.x86_64-linux.context-gauge =
        let
          pkgs = self.inputs.nixpkgs.legacyPackages.x86_64-linux;
        in
        pkgs.runCommandLocal "check-context-gauge"
          {
            nativeBuildInputs = [ pkgs.bun ];
          }
          ''
            cp -r ${./modules/home/pi/context-gauge} src
            cd src
            export HOME="$TMPDIR"
            bun test
            touch $out
          '';

      ##
      # Pi loads this extension as a local package, so the derivation root has to
      # work as one: runtime imports, WASM grammars and the host peer boundary are
      # checked with Pi's own loader, a fresh HOME and no package caches.
      ##
      checks.x86_64-linux.pi-lsp-extension =
        let
          pkgs = self.inputs.nixpkgs.legacyPackages.x86_64-linux;
        in
        pkgs.runCommandLocal "check-pi-lsp-extension"
          {
            nativeBuildInputs = [ pkgs.nodejs ];
          }
          ''
            export HOME="$TMPDIR/home"
            mkdir -p "$HOME"
            unset NODE_PATH
            node ${./pkgs/pi-lsp-extension/check-load.mjs} ${self.packages.x86_64-linux.pi-lsp-extension} ${pkgs.pi-coding-agent}
            touch $out
          '';

      ##
      # The packaged extensions are loaded the way Pi loads them, with a fresh
      # HOME and no NODE_PATH. Neither declares its tools at load time -- 0.90
      # activates them per session -- so this asserts that the entry transpiles and
      # every runtime dependency resolves, which is the failure that leaves `pi
      # --version` working while sessions die.
      ##
      checks.x86_64-linux.pi-subagents =
        let
          pkgs = self.inputs.nixpkgs.legacyPackages.x86_64-linux;
        in
        pkgs.runCommandLocal "check-pi-subagents"
          {
            nativeBuildInputs = [ pkgs.nodejs ];
          }
          ''
            export HOME="$TMPDIR/home"
            mkdir -p "$HOME"
            unset NODE_PATH
            node ${./pkgs/pi-extension-check/check-load.mjs} ${self.packages.x86_64-linux.pi-subagents} ${pkgs.pi-coding-agent}
            touch $out
          '';

      checks.x86_64-linux.pi-mcp-adapter =
        let
          pkgs = self.inputs.nixpkgs.legacyPackages.x86_64-linux;
        in
        pkgs.runCommandLocal "check-pi-mcp-adapter"
          {
            nativeBuildInputs = [ pkgs.nodejs ];
          }
          ''
            export HOME="$TMPDIR/home"
            mkdir -p "$HOME"
            unset NODE_PATH
            node ${./pkgs/pi-extension-check/check-load.mjs} ${self.packages.x86_64-linux.pi-mcp-adapter} ${pkgs.pi-coding-agent}
            touch $out
          '';

      checks.x86_64-linux.pi-codex-compact =
        let
          pkgs = self.inputs.nixpkgs.legacyPackages.x86_64-linux;
        in
        pkgs.runCommandLocal "check-pi-codex-compact"
          {
            nativeBuildInputs = [ pkgs.nodejs ];
          }
          ''
            export HOME="$TMPDIR/home"
            export PI_OFFLINE=1
            mkdir -p "$HOME"
            unset NODE_PATH
            node ${./pkgs/pi-extension-check/check-load.mjs} ${self.packages.x86_64-linux.pi-codex-compact} ${pkgs.pi-coding-agent}
            touch $out
          '';

      ##
      # I actively despise this shit OS.
      # How do they manage to make it so f***ing user-unfriendly?
      ##
      darwinConfigurations."Zanes-MacBook-Air" = self.inputs.nix-darwin.lib.darwinSystem {
        system = "aarch64-darwin";
        modules = [
          self.inputs.home-manager.darwinModules.home-manager
          ./darwin/hosts/zanes-macbook-air
          { nixpkgs.overlays = [ self.overlays.default ]; }
        ];
      };

      darwinConfigurations."ANGELUS" = self.inputs.nix-darwin.lib.darwinSystem {
        system = "aarch64-darwin";
        modules = [
          self.inputs.home-manager.darwinModules.home-manager
          ./darwin/hosts/angelus
          { nixpkgs.overlays = [ self.overlays.default ]; }
        ];
      };
    };
}
