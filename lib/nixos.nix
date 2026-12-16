# lib/nixos.nix
#
# Custom system builder helper for creating unified NixOS hosts with sane,
# standardized modules and consistent execution environments.

{ self, tailnet }:

{ hostname
, # Default to x86_64-linux
  platform ? "x86_64-linux"
, # Extra modules to include
  modules ? [ ]
, ...
}:

let
  nixpkgsLib = self.inputs.nixpkgs.lib;
  lib = nixpkgsLib.extend (
    _: prev: prev // (builtins.removeAttrs self.outputs.lib [ "nixosSystem" ])
  );
in
nixpkgsLib.nixosSystem {
  pkgs = self.outputs.legacyPackages.${platform};

  specialArgs = {
    inherit
      lib
      self
      tailnet
      hostname
      platform
      ;
  };

  modules =
    with self.inputs;
    [
      nix-topology.nixosModules.default
      nixos-wsl.nixosModules.default
      base16.nixosModule
      disko.nixosModules.disko
      impermanence.nixosModules.impermanence
      sops-nix.nixosModules.sops
      home-manager.nixosModules.default
      tsnsrv.nixosModules.default
      driftwm.nixosModules.default
      jovian.nixosModules.default
      # Compatibility for dit0's use of lib.writeJSON; remove when fixed upstream.
      ({ lib, pkgs, ... }@args: import dit0.nixosModules.default (args // {
        lib = lib // {
          writeJSON = name: value: pkgs.writeText name (builtins.toJSON value);
        };
      }))
      dit0.nixosModules.client
      # velvet.nixosModules.default
      run0-sudo-shim.nixosModules.default
      ../modules
      ../hosts/${hostname}.nix
    ]
    ++ modules;
}
