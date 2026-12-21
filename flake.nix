{
  description = "Home Manager configuration";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixpkgs-unstable";

    # https://github.com/DeterminateSystems/determinate/releases
    determinate.url = "https://flakehub.com/f/DeterminateSystems/determinate/3.25.0";

    nix-darwin.url = "github:LnL7/nix-darwin/master";
    nix-darwin.inputs.nixpkgs.follows = "nixpkgs";

    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    sops-nix = {
      url = "github:Mic92/sops-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    catppuccin = {
      url = "github:catppuccin/nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    mac-app-util.url = "github:hraban/mac-app-util";

    nixgl = {
      url = "github:nix-community/nixGL";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # No nixpkgs follows: the nkl-sofka cache is built against sofka's own pin.
    sofka.url = "github:nklmilojevic/sofka";

    tuxpods = {
      url = "github:kevinrudde/tuxpods";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Private repository: the GitHub API token of nix.conf does not reach it, SSH does.
    spindle = {
      url = "git+ssh://git@github.com/kevinrudde/spindle";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    { self
    , nixpkgs
    , determinate
    , nix-darwin
    , home-manager
    , sops-nix
    , catppuccin
    , mac-app-util
    , nixgl
    , sofka
    , tuxpods
    , spindle
    , ...
    }:
    let
      supportedSystems = [ "x86_64-linux" "aarch64-linux" "aarch64-darwin" ];
      forAllSystems = nixpkgs.lib.genAttrs supportedSystems;
      extraArgs = {
        inputs = {
          inherit sops-nix catppuccin mac-app-util nixgl sofka tuxpods spindle;
        };
      };
      mkPkgs = system: import nixpkgs {
        inherit system;
        config.allowUnfree = true;
      };
    in
    {

      darwinConfigurations = {
        phobos = nix-darwin.lib.darwinSystem {
          specialArgs = extraArgs // {
            remapKeys = false;
          };
          system = "aarch64-darwin";
          modules = [
            ./systems/phobos
            home-manager.darwinModules.default
            {
              home-manager.useGlobalPkgs = true;
              home-manager.useUserPackages = true;
              home-manager.extraSpecialArgs = extraArgs;
            }
            determinate.darwinModules.default
            {
              determinateNix.enable = true;
              determinateNix.customSettings = {
                auto-optimise-store = true;
                lazy-trees = true;
                trusted-users = [ "root kevin" ];
                extra-substituters = "https://nkl-sofka.cachix.org";
                trusted-substituters = "https://cachix.cachix.org https://nixpkgs.cachix.org https://nkl-sofka.cachix.org";
                trusted-public-keys = "cachix.cachix.org-1:eWNHQldwUO7G2VkjpnjDbWwy4KQ/HNxht7H4SSoMckM= nixpkgs.cachix.org-1:q91R6hxbwFvDqTSDKwDAV4T5PxqXGxswD8vhONFMeOE= cache.nixos.org-1:6NCHdD59X431o0gWypbMrAURkbJ16ZPMQFGspcDShjY= nkl-sofka.cachix.org-1:hLg9frFNJynrxe7SSBb/p6pbawlpZmG10bw+wLsTufw=";
              };
            }
          ];
        };
      };

      homeConfigurations = {

        # CachyOS desktop (RX 7900 XTX)
        "kevin@tachyon" = home-manager.lib.homeManagerConfiguration {
          modules = [ ./home/tachyon.nix ];
          pkgs = mkPkgs "x86_64-linux";
          extraSpecialArgs = extraArgs;
        };

        # Fedora-based Linux host (Asahi)
        "kevin@deimos" = home-manager.lib.homeManagerConfiguration {
          modules = [ ./home/deimos.nix ];
          pkgs = mkPkgs "aarch64-linux";
          extraSpecialArgs = extraArgs;
        };

        # CachyOS Hyprland host (Dell XPS 16)
        "kevin@hyperion" = home-manager.lib.homeManagerConfiguration {
          modules = [ ./home/hyperion.nix ];
          pkgs = mkPkgs "x86_64-linux";
          extraSpecialArgs = extraArgs;
        };
      };
    };
}
