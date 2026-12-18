# Custom system builder helper for creating unified nix-darwin hosts.

{ self, tailnet }:

{ hostname
, # Default to Apple Silicon
  platform ? "aarch64-darwin"
, # Extra modules to include
  modules ? [ ]
, ...
}:

self.inputs.nix-darwin.lib.darwinSystem {
  system = platform;

  specialArgs = {
    inherit
      self
      tailnet
      hostname
      platform
      ;
  };

  modules = [
    self.inputs.home-manager.darwinModules.home-manager
    ../modules/darwin
    ../hosts/${hostname}.nix
  ] ++ modules;
}
