{
  description = "NixOS RHEA";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    nixpkgs-stable.url = "github:NixOS/nixpkgs/nixos-26.11";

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

    firefox-addons = {
      url = "gitlab:rycee/nur-expressions?dir=pkgs/firefox-addons";
      inputs.nixpkgs.follows = "nixpkgs";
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
    # Deliberately on its own nixpkgs (no follows): numtide's binary cache
    # (roles/common.nix) only has builds made with their nixpkgs.
    llm-agents.url = "github:numtide/llm-agents.nix";

    # thea's hardware support (ASUS Zenbook A16, Snapdragon X2): patched kernel,
    # device tree, firmware (fetched from ASUS's public driver package), audio.
    # Pinned to a commit: every bump recompiles the kernel on thea, so bump it
    # deliberately (change the rev), not with every `update`. Its own nixpkgs
    # (no follows): the kernel is built with it (hosts/thea), so a system
    # nixpkgs update doesn't rebuild the kernel either.
    glymur-flake.url = "github:burk3/glymur-flake/aa9cb2b9da59d5eb582c83481c54a171769cafd1";
  };

  outputs = inputs@{ self, nixpkgs, home-manager, firefox-addons, plasma-manager, ... }:
    let
      # Every host gets the same modules; hosts/<name> picks what it enables
      # and sets its own nixpkgs.hostPlatform.
      mkHost = name: nixpkgs.lib.nixosSystem {
        specialArgs = { inherit inputs; };
        modules = [
          ./hosts/${name}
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
          {
            home-manager.useGlobalPkgs = true;
            home-manager.useUserPackages = true;
            home-manager.extraSpecialArgs = { inherit inputs; };
            home-manager.users.iztiev = import ./home-manager/home.nix;
            home-manager.sharedModules = [
              plasma-manager.homeModules.plasma-manager
              inputs.cosmic-manager.homeManagerModules.cosmic-manager
            ];
          }
        ];
      };
    in {
      nixosConfigurations = nixpkgs.lib.genAttrs [ "rhea" "thea" ] mkHost;
    };
}
