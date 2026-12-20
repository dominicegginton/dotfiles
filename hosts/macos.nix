{ platform, ... }:

{
  nixpkgs.hostPlatform = platform;

  system = {
    primaryUser = "dominicegginton";
    stateVersion = 6;
  };

  homebrew = {
    enable = true;
    masApps = {
      Allume = 1501563902;
      "Apple Developer" = 640199958;
      Keynote = 361285480;
      Numbers = 361304891;
      Tailscale = 1475387142;
      TestFlight = 899247664;
      Xcode = 497799835;
    };
  };

  users.users.dominicegginton.home = "/Users/dominicegginton";
}
