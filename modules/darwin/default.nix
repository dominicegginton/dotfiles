{ lib, pkgs, self, tailnet, ... }:

{
  nixpkgs = {
    overlays = [ self.outputs.overlays.default ];
    config.allowUnfreePredicate = pkg:
      builtins.elem (lib.getName pkg) (lib.concatLists (lib.attrValues (import ../../lib/unfree-packages.nix)));
  };

  nix = {
    settings.experimental-features = [
      "nix-command"
      "flakes"
    ];

    gc = {
      automatic = true;
      interval = [
        {
          Weekday = 7;
          Hour = 3;
          Minute = 0;
        }
      ];
      options = "--delete-older-than 7d";
    };

    optimise = {
      automatic = true;
      interval = [
        {
          Weekday = 7;
          Hour = 4;
          Minute = 0;
        }
      ];
    };
  };

  programs.zsh.enable = true;

  environment.systemPackages = with pkgs; [
    curl
    git
    git-lfs
    gitleaks
    gnupg
    nix-gc-dangling-links
    nix-output-monitor
    openssh
    openssl
    pinentry-curses
    socat
    wget
    sc
    caffinate
  ];

  home-manager = {
    useGlobalPkgs = true;
    useUserPackages = true;
    extraSpecialArgs = { inherit tailnet; };
    users.dominicegginton = {
      imports = [ ../../home/dom/default.nix ];
      home = {
        username = "dominicegginton";
        homeDirectory = "/Users/dominicegginton";
        stateVersion = "26.11";
      };
    };
  };
}
