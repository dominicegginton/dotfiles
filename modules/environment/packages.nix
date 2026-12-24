{ pkgs
, config
, lib
, ...
}:

let
  hasGraphical = config.display.gnome.enable || config.display.driftwm.enable;
in
{
  # Core system packages
  environment.systemPackages =
    with pkgs;
    [
      antigravity-cli
      bubblewrap
      clamav
      curl
      git
      git-lfs
      gitleaks
      gnupg
      nix-gc-dangling-links
      nix-output-monitor
      opencryptoki
      openssh
      openssl
      pinentry-curses
      socat
      vulnix
      vlock
      wget
      sc
      caffinate
    ]
    ++ lib.optional (!config.wsl.enable) run0-sudo-shim
    ++ lib.optional hasGraphical vimb;

  environment.defaultPackages = lib.mkDefault [ ];
}
