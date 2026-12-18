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

    nix-claude-code = {
      url = "github:ryoppippi/nix-claude-code";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Claude Desktop: Anthropic's official .deb, repackaged (unofficial flake).
    # A bot bumps it to each new release; `nix flake update` picks it up.
    claude-desktop = {
      url = "github:aaddrick/claude-desktop-debian";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # AI coding tools, bumped daily by a bot (numtide). Used for Google's
    # Antigravity CLI (agy) and app; nixpkgs trails their releases.
    llm-agents = {
      url = "github:numtide/llm-agents.nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Private: thea's ASUS-signed DSP firmware, copied from its Windows install.
    # Fetched over SSH, so fetching it needs a key with access to the repo.
    glymur-firmware.url = "git+ssh://git@github.com/iztiev/glymur-firmware";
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
              inputs.nix-claude-code.overlays.default
              inputs.claude-desktop.overlays.default
              # Packages under pkgs.llm-agents.*, built with this nixpkgs.
              inputs.llm-agents.overlays.shared-nixpkgs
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
