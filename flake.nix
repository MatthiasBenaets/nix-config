#
#  flake.nix *             
#   ├─ ./hosts
#   │   └─ default.nix
#   └─ ./nix
#       └─ default.nix
#

{
  description = "Nix & NixOS System Flake Configuration";

  inputs = # References Used by Flake
    {
      nixpkgs.url = "github:nixos/nixpkgs/nixos-unstable";
      nixpkgs-stable.url = "github:nixos/nixpkgs/nixos-26.11";
      nixpkgs-unstable.url = "github:nixos/nixpkgs/nixos-unstable";
      sops-nix.url = "github:Mic92/sops-nix"; # Sops Nix Secure Secretes Manager
      disko.url = "github:nix-community/disko";

      home-manager = {

        # User Environment Manager
        url = "github:nix-community/home-manager";
        inputs.nixpkgs.follows = "nixpkgs";
      };
      gradient = {
        url = "github:caldetas/gradient/gradient-add-additional-proxy-headers";
      };
    };

  outputs = inputs @ { self, nixpkgs, nixpkgs-stable, nixpkgs-unstable, home-manager, sops-nix, gradient, disko, ... }: # Function telling flake which inputs to use
    let
      vars = {
        # Variables Used In Flake
        user = "caldetas";
        location = "/home/caldetas/Desktop/nixos-config";
        terminal = "kitty";
        term = "xterm-kitty";
        editor = "nano";
        domain = "caldetas.com";
      };
    in
    {
      nixosConfigurations = (
        # NixOS Configurations
        import ./hosts {
          inherit (nixpkgs) lib;
          inherit inputs nixpkgs nixpkgs-unstable nixpkgs-stable home-manager vars sops-nix gradient disko; # Inherit inputs
        }
      );

      homeConfigurations = (
        # Nix Configurations
        import ./nix {
          inherit (nixpkgs) lib;
          inherit inputs nixpkgs nixpkgs-unstable nixpkgs-stable home-manager vars sops-nix;
        }
      );
    };
}
