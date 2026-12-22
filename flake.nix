{
  description = "NixOS fleet: rhea, thea, gaia, xraya";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    nixpkgs-stable.url = "github:NixOS/nixpkgs/nixos-26.11";

    # The nixpkgs of llm-agents and glymur-flake, named here so flake.lock shows
    # what each copy is for (left to those flakes, Nix numbers them nixpkgs_2,
    # nixpkgs_3...). Each must match its flake's own pin exactly, or what they
    # build no longer matches their binary caches (llm-agents) or recompiles
    # the kernel (glymur). See the inputs below.
    nixpkgs-llm-agents.url = "github:NixOS/nixpkgs/nixpkgs-unstable";
    nixpkgs-glymur.url = "github:NixOS/nixpkgs/fe13242281a67641c0102cdb1087f0ebe586c7df";

    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    disko = {
      url = "github:nix-community/disko/latest";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    lanzaboote = {
      url = "github:nix-community/lanzaboote";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Firefox's YouTube style (modules/home-manager/firefox/addons.nix):
    # after changing it there, `nix flake update stylus` and rebuild
    stylus = {
      url = "github:iztiev/stylus";
      flake = false;
    };

    plasma-manager = {
      url = "github:nix-community/plasma-manager";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.home-manager.follows = "home-manager";
    };

    cosmic-manager = {
      url = "github:HeitorAugustoLN/cosmic-manager";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.home-manager.follows = "home-manager";
    };

    sops-nix = {
      url = "github:mic92/sops-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    
    ncalayer = {
      url = "github:iztiev/NCALayer-Linux";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    izosevka = {
      url = "github:iztiev/Izosevka";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # AI coding tools, bumped daily by a bot (numtide): Claude Code, Claude
    # Desktop, Google's Antigravity CLI (agy) and app, ccusage. nixpkgs trails
    # their releases; `nix flake update llm-agents` picks up new ones.
    # Deliberately on its own nixpkgs, not the system's: numtide's binary cache
    # (roles/common.nix) only has builds made with their nixpkgs. That is
    # nixpkgs-llm-agents, locked to the revision in llm-agents' own flake.lock:
    # `update` (modules/home-manager/update) re-syncs it after each update.
    llm-agents.url = "github:numtide/llm-agents.nix";
    llm-agents.inputs.nixpkgs.follows = "nixpkgs-llm-agents";

    # thea's hardware support (ASUS Zenbook A16, Snapdragon X2): patched kernel,
    # device tree, firmware (fetched from ASUS's public driver package), audio.
    # Pinned to a commit: every bump recompiles the kernel on thea, so bump it
    # deliberately (change the rev), not with every `update`. Its own nixpkgs,
    # nixpkgs-glymur (not the system's): the kernel is built with it
    # (hosts/thea), so a system nixpkgs update doesn't rebuild the kernel either.
    # nixpkgs-glymur is pinned to the revision glymur-flake's own flake.lock
    # uses; when bumping glymur-flake, copy its new one:
    #   nix flake metadata --json github:burk3/glymur-flake/<rev> | jq -r .locks.nodes.nixpkgs.locked.rev
    glymur-flake.url = "github:burk3/glymur-flake/aa9cb2b9da59d5eb582c83481c54a171769cafd1";
    glymur-flake.inputs.nixpkgs.follows = "nixpkgs-glymur";

    # gaia's hardware support (MacBook Pro 16" 2019, T2 chip): the t2linux
    # kernel and drivers (hosts/gaia).
    nixos-hardware.url = "github:NixOS/nixos-hardware";
    nixos-hardware.inputs.nixpkgs.follows = "nixpkgs";
  };

  outputs = inputs@{ self, nixpkgs, home-manager, plasma-manager, ... }:
    let
      # Every host gets the same modules; hosts/<name> picks what it enables
      # and sets its own nixpkgs.hostPlatform.
      mkHost = name: nixpkgs.lib.nixosSystem {
        specialArgs = { inherit inputs; };
        modules = [
          ./hosts/${name}
          # The commit each system was built from: `nixos-version
          # --configuration-revision` on the machine. "<rev>-dirty" when built
          # with uncommitted changes.
          { system.configurationRevision = self.rev or self.dirtyRev or null; }
          inputs.disko.nixosModules.disko
          ./modules/nixos

          inputs.lanzaboote.nixosModules.lanzaboote
          inputs.sops-nix.nixosModules.sops
          inputs.ncalayer.nixosModules.default
          inputs.izosevka.nixosModules.default
          {
            nixpkgs.overlays = [
              # Packages under pkgs.llm-agents.*, exactly as numtide builds
              # them, so they come prebuilt from cache.numtide.com.
              (final: _: {
                llm-agents = inputs.llm-agents.packages.${final.stdenv.hostPlatform.system};
              })
            ];
          }

          home-manager.nixosModules.home-manager
          ({ config, lib, ... }: {
            home-manager.useGlobalPkgs = true;
            home-manager.useUserPackages = true;
            home-manager.extraSpecialArgs = { inherit inputs; };
            # Not on minimal servers (roles/minimal.nix)
            home-manager.users = lib.mkIf (!config.roles.minimal.enable) {
              iztiev = import ./home-manager/home.nix;
            };
            home-manager.sharedModules = [
              plasma-manager.homeModules.plasma-manager
              inputs.cosmic-manager.homeManagerModules.cosmic-manager
            ];
          })
        ];
      };
    in {
      nixosConfigurations = nixpkgs.lib.genAttrs [ "rhea" "thea" "gaia" "xraya" "anthea" "freya" ] mkHost;

      # Development shells, one per project: develop <name>, i.e.
      # nix develop ~/nixos#<name> (devshells/<name>.nix)
      devShells = nixpkgs.lib.genAttrs [ "x86_64-linux" "aarch64-linux" ] (system:
        let pkgs = nixpkgs.legacyPackages.${system}; in {
          dip-liquid-mx = import ./devshells/dip-liquid-mx.nix { inherit pkgs; };
          liquid-gen-apps = import ./devshells/liquid-gen-apps.nix { inherit pkgs; };
        });
    };
}
