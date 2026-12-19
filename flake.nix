{
  description = "NixOS configuration and home-manager configurations";
  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-unstable";
    nixos-hardware = {
      url = "github:NixOS/nixos-hardware/master";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    darwin = {
      url = "github:lnl7/nix-darwin/master";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    agenix = {
      url = "github:ryantm/agenix";
    };
    niri = {
      url = "github:sodiboo/niri-flake";
    };
    stylix = {
      url = "github:danth/stylix";
    };
    emacs-overlay = {
      url = "github:nix-community/emacs-overlay";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    nix-doom-emacs-unstraightened = {
      url = "github:marienz/nix-doom-emacs-unstraightened";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.emacs-overlay.follows = "emacs-overlay";
    };
    backlog-md = {
      url = "github:MrLesk/Backlog.md";
    };
    paved-paths = {
      url = "git+https://forge.int.r12.sh/jammus/paved-paths";
    };
    media-extensions = {
      url = "git+ssh://gitea@forge.int.r12.sh:2222/jammus/media-extensions.nix.git";
    };
    secrets = {
      url = "git+ssh://git@github.com/jammus/secrets.git";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.agenix.follows = "agenix";
    };
    llm-agents = {
      url = "github:numtide/llm-agents.nix";
    };
  };
  outputs = inputs@{
    home-manager, nixpkgs, darwin, agenix,
    niri, stylix, secrets, paved-paths,
    nixos-hardware,
    ...}:
  {
    nixosConfigurations.playground = nixpkgs.lib.nixosSystem {
      system = "x86_64-linux";
      modules = [
        ./hosts/playground/configuration.nix
        ./common/desktop.nix
        home-manager.nixosModules.home-manager {
          home-manager.useUserPackages = true;
          home-manager.extraSpecialArgs = { inherit inputs; };
          home-manager.users.jammus = {
            imports = [
              ./home/default.nix
              ./home/linux-desktop.nix
            ];
          };
        } 
      ];
    };
    nixosConfigurations.nixos-wsl = nixpkgs.lib.nixosSystem {
      system = "x86_64-linux";
      modules = [
        ./hosts/nixos-wsl/configuration.nix
        home-manager.nixosModules.home-manager {
          home-manager.useUserPackages = true;
          home-manager.users.jammus = {
            imports = [
              ./home/default.nix
            ];
          };
        } 
      ];
    };
    nixosConfigurations.moosebird = nixpkgs.lib.nixosSystem {
      system = "x86_64-linux";
      modules = [
        ./hosts/moosebird/configuration.nix
        ./common/desktop.nix
        home-manager.nixosModules.home-manager {
          home-manager.useUserPackages = true;
          home-manager.extraSpecialArgs = { inherit inputs; };
          home-manager.users.jammus = {
            imports = [
              ./home/default.nix
              ./home/linux-desktop.nix
            ];
          };
        } 
      ];
    };
    nixosConfigurations.giant-head = nixpkgs.lib.nixosSystem {
      system = "x86_64-linux";
      modules = [
        agenix.nixosModules.default
        secrets.nixosModules.secrets
        stylix.nixosModules.stylix
        niri.nixosModules.niri
        ./hosts/giant-head/configuration.nix
        ./common/desktop.nix
        home-manager.nixosModules.home-manager {
          home-manager.useUserPackages = true;
          home-manager.extraSpecialArgs = { inherit inputs; };
          home-manager.users.jammus = {
            imports = [
              ./home/default.nix
              ./home/linux-desktop.nix
              ./hosts/giant-head/home.nix
            ];
            home.packages = [
              paved-paths.packages.x86_64-linux.init-project
            ];
          };
        } 
      ];
      specialArgs = {
        inherit inputs;
      };
    };
    nixosConfigurations.lagavulin = nixpkgs.lib.nixosSystem {
      system = "x86_64-linux";
      modules = [
        nixos-hardware.nixosModules.apple-t2
        nixos-hardware.nixosModules.apple-macbook-pro
        stylix.nixosModules.stylix
        niri.nixosModules.niri
        ./hosts/lagavulin/configuration.nix
        ./common/desktop.nix
        home-manager.nixosModules.home-manager {
          home-manager.useUserPackages = true;
          home-manager.extraSpecialArgs = { inherit inputs; };
          home-manager.users.jammus = {
            imports = [
              ./home/default.nix
              ./home/linux-desktop.nix
              ./hosts/lagavulin/home.nix
            ];
            home.packages = [
              paved-paths.packages.x86_64-linux.init-project
            ];
          };
        }
      ];
    };
    nixosConfigurations.taskmaster = nixpkgs.lib.nixosSystem {
      system = "x86_64-linux";
      modules = [
        agenix.nixosModules.default
        secrets.nixosModules.secrets
        ./hosts/taskmaster/configuration.nix
        home-manager.nixosModules.home-manager {
          home-manager.useUserPackages = true;
          home-manager.extraSpecialArgs = { inherit inputs; };
          home-manager.users.jammus = {
            imports = [
              ./home/default.nix
              ./home/linux.nix
              ./hosts/taskmaster/home.nix
            ];
            home.packages = [
              paved-paths.packages.x86_64-linux.init-project
            ];
          };
        }
      ];
      specialArgs = {
        inherit inputs;
      };
    };
    nixosConfigurations.pistachio = nixpkgs.lib.nixosSystem {
      system = "aarch64-linux";
      modules = [
        ./hosts/pistachio/configuration.nix
        home-manager.nixosModules.home-manager {
          home-manager.useUserPackages = true;
          home-manager.users.jammus = {
            imports = [
              ./home/default.nix
            ];
          };
        } 
      ];
    };
    darwinConfigurations.chuckd = darwin.lib.darwinSystem {
      system = "aarch64-darwin";
      modules = [
        ./hosts/chuckd/configuration.nix
        home-manager.darwinModules.home-manager {
          home-manager.useUserPackages = true;
          home-manager.extraSpecialArgs = { inherit inputs; };
          home-manager.users."james.scott" = {
            imports = [
              ./home/default.nix
              ./home/darwin-desktop.nix
            ];
          };
        }
      ];
    };
    darwinConfigurations.book-of-stabbing = darwin.lib.darwinSystem {
      system = "x86_64-darwin";
      modules = [
        ./hosts/book-of-stabbing/configuration.nix
        home-manager.darwinModules.home-manager {
          home-manager.useUserPackages = true;
          home-manager.extraSpecialArgs = { inherit inputs; };
          home-manager.users.jammus = {
            imports = [
              ./home/default.nix
              ./home/darwin-desktop.nix
            ];
          };
        }
      ];
    };
    nixosConfigurations.time-eater = nixpkgs.lib.nixosSystem {
      system = "x86_64-linux";
      modules = [
        ./hosts/time-eater/configuration.nix
        home-manager.nixosModules.home-manager {
          home-manager.useUserPackages = true;
          home-manager.users.jammus = {
            imports = [
              ./home/default.nix
            ];
          };
        }
      ];
    };
    nixosConfigurations.byrd = nixpkgs.lib.nixosSystem {
      system = "x86_64-linux";
      modules = [
        ./hosts/byrd/configuration.nix
        home-manager.nixosModules.home-manager {
          home-manager.useUserPackages = true;
          home-manager.extraSpecialArgs = { inherit inputs; };
          home-manager.users.jammus = {
            imports = [
              ./home/default.nix
              ./home/linux.nix
            ];
          };
        }
      ];
      specialArgs = {
        inherit inputs;
      };
    };
  };
}
