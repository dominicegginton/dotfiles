{ platform, ... }:

{
  nixpkgs.hostPlatform = platform;

  system = {
    primaryUser = "dominicegginton";
    stateVersion = 6;
  };

  users.users.dominicegginton.home = "/Users/dominicegginton";
}
