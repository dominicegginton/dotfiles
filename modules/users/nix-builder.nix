{ lib, ... }:

with lib;

{
  # Nix-builder user configuration
  config.users.users.nix-builder = {
    enable = lib.mkDefault true;
    description = "System administrator";
    isNormalUser = lib.mkDefault false;
    isSystemUser = lib.mkDefault true;
    hashedPassword = lib.mkDefault null;
  };
}

