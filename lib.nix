## lib.nix
#
# Custom library functions and helpers for use throughout the dotfiles flake.
# These functions extend the standard nixpkgs library and provide domain-specific
# logic for managing infrastructure, hostnames, and system configurations.
#
# This file is imported as self.outputs.lib and merged with nixpkgs lib in overlays.nix.

{ self }:

let
  inherit (self.inputs.nixpkgs) lib;
in

rec {
  # Derivations from an overlay package set (ignores recurseForDerivations).
  packageSetToList = set: lib.filter lib.isDerivation (lib.attrValues set);

  # Primary domain for the infrastructure (used for FQDNs, certs, etc.)
  domain = "dominicegginton.dev";

  # Tailscale network domain used for mesh networking
  tailnet = "soay-puffin.ts.net";

  # Hostnames defined in the flake outputs, extracted from nixosConfigurations
  hostnames = lib.attrNames self.outputs.nixosConfigurations;

  # Helper to create a singleton service assertion across the infrastructure
  mkSingletonAssertion =
    name: enablePath:
    let
      enabledHosts = lib.filter
        (
          host: lib.attrByPath enablePath false self.outputs.nixosConfigurations.${host}.config
        )
        hostnames;
    in
    {
      assertion = lib.length enabledHosts <= 1;
      message = "services.${name} is a singleton service and can only be enabled on one host in the infrastructure at a time. Enabled hosts: ${lib.concatStringsSep ", " enabledHosts}";
    };

  # Custom maintainer definitions merged with nixpkgs.
  # This allows using personal maintainer info in package definitions and overlays.
  maintainers = import ./lib/maintainers.nix { inherit lib; };

  # OpenTofu helpers for declarative, reproducible infrastructure builds
  opentofu = pkgs: import ./lib/opentofu.nix { inherit pkgs; };
  tofu = opentofu;
  terraform = opentofu;

  # Helper to define a NixOS system with standard defaults
  # Used in flake.nix for all host definitions
  nixosSystem = import ./lib/nixos.nix { inherit self tailnet; };

  # Helper to define a macOS system with standard defaults
  # Used in flake.nix for all Darwin host definitions
  darwinSystem = import ./lib/darwin.nix { inherit self tailnet; };

  # Helper to resolve host-specific or shared sops secret file path for a NixOS config
  sopsFileForHost =
    config:
    let
      hostSopsFile = ./secrets/hosts + "/${config.networking.hostName}.yaml";
      sharedSopsFile = ./secrets/global.yaml;
    in
    if builtins.pathExists hostSopsFile then
      hostSopsFile
    else if builtins.pathExists sharedSopsFile then
      sharedSopsFile
    else
      null;

  inherit (import ./lib/systemd.nix { inherit lib; }) mkHardenedSystemdServiceConfig;
}
