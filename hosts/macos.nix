{ platform, ... }:

{
  nixpkgs.hostPlatform = platform;

  system = {
    primaryUser = "dom";
    stateVersion = 6;
  };

  users.users.dom.home = "/Users/dom";
}
