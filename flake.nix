{
  description = "Strata Terminal with CUDA and a NixPak launcher for NixOS";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    nixpak.url = "github:nixpak/nixpak";
    nixpak.inputs.nixpkgs.follows = "nixpkgs";
  };

  outputs =
    { nixpkgs, nixpak, ... }:
    let
      system = "x86_64-linux";
      pkgs = nixpkgs.legacyPackages.${system};
      inherit (pkgs) lib;
      inherit (import ./package.nix { inherit pkgs; }) strata runtime entrypoint;
      strata-sandboxed = import ./sandbox.nix {
        inherit pkgs runtime entrypoint;
        mkNixPak = nixpak.lib.nixpak { inherit pkgs lib; };
      };
    in
    {
      packages.${system} = {
        default = strata;
        inherit strata strata-sandboxed;
      };
    };
}
