# Install-only flake for lagavulin.
#
# Why this exists: the real ./flake.nix declares three inputs that are only
# reachable from inside the house (taskmaster:3000, forge.int.r12.sh) plus one
# over SSH to a private GitHub repo (secrets). `nixos-install --flake` fetches
# *every* locked input, so installing straight from ./flake.nix in a live
# environment fails on those three regardless of whether lagavulin uses them.
#
# This file declares only the public subset that lagavulin's module tree
# actually touches, and drops the only private dependency in that tree (the
# paved-paths package in home.packages). Everything else — including
# stateVersion and every option in configuration.nix — is byte-identical to
# the real host, so the installed system is not a stopgap you have to replace.
#
# Usage, from the ESP after copying the repo there:
#    cp flake-install.nix flake.nix
#    nixos-install --flake .#lagavulin
#
# After first boot, on a network that can reach the forge, switch to the real
# flake and `nixos-rebuild switch --flake <repo>#lagavulin` to pick up
# paved-paths.

{
  description = "lagavulin install-only configuration";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-unstable";
    nixos-hardware = {
      url = "github:NixOS/nixos-hardware/master";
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
    llm-agents = {
      url = "github:numtide/llm-agents.nix";
    };
  };

  outputs = inputs@{
    home-manager,
    nixpkgs,
    niri,
    stylix,
    ...
  }: {
    nixosConfigurations.lagavulin = nixpkgs.lib.nixosSystem {
      system = "x86_64-linux";
      modules = [
        inputs.nixos-hardware.nixosModules.apple-t2
        inputs.nixos-hardware.nixosModules.apple-macbook-pro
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
            ];
            # paved-paths dropped here — it is the only private input this
            # host's tree consumes. Re-added by the real flake after install.
          };
        }
      ];
    };
  };
}
