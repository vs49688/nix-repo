{ self }:
rec {
  mkSystem =
    {
      nixpkgs ? self.inputs.nixpkgs-nixos,
      home-manager ? self.inputs.home-manager,
    }:
    nixpkgs.lib.nixosSystem {
      modules = [
        home-manager.nixosModules.home-manager
        self.outputs.nixosModules.nixos-base
        self.outputs.nixosModules.default
        self.outputs.nixosModules.sops
        self.inputs.impermanence.nixosModules.impermanence
        self.inputs.sops-nix.nixosModules.sops
        (
          { config, ... }:
          let
            lowPrio = nixpkgs.lib.mkOverride 2000;
          in
          {

            # I hate this shit
            nixpkgs.config.permittedInsecurePackages = [
              "olm-3.2.16"
              "squid-7.0.1"

              # CVE-2026-111497 and CVE-2026-114938 are fixed in clion 2026.3.x,
              # which cannot be packaged while clion-radler depends on libsoup_2_4
              # and webkitgtk_4_0 (NixOS/nixpkgs#590447). 111497 does not apply here:
              # Linux already substitutes the bundled .NET for sdk_10_0-source. The
              # libwebkit2gtk/libsoup path belongs to libmsalruntime.so, which only
              # serves Azure Artifacts auth and is enabled on Windows alone. 114938
              # is undocumented upstream and accepted. Drop this when nixpkgs ships
              # 2026.3 -- issue #18.
              "clion-2026.2.4.1"
            ];

            home-manager.useGlobalPkgs = true;
            home-manager.useUserPackages = true;
            home-manager.sharedModules = [
              self.inputs.sops-nix.homeManagerModules.sops
            ];

            # Until the modules are updated to use osConfig.
            home-manager.extraSpecialArgs = {
              hostName = config.networking.hostName;
            };

            # So nix flake check can pass without overrides.
            settings.primaryUser = lowPrio "nixos";
            settings.users.nixos = lowPrio {
              fullName = "NixOS User";
              username = "nixos";
              email = "nixos@example.com";
              home = "/home/nixos";
              sshKeyPath = "~/.ssh/id_ed25519";
              gpgKeyId = "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA";
              authorizedKeys = [
                "ssh-ed25519 AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA nixos@SYSTEM"
              ];
            };

            home-manager.users.${config.settings.primaryUser.username}.home.stateVersion = lowPrio "21.11";
          }
        )
      ];
    };
}
