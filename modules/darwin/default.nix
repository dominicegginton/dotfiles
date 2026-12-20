{ lib, pkgs, self, tailnet, ... }:

{
  nixpkgs = {
    overlays = [ self.outputs.overlays.default ];
    config.allowUnfreePredicate = pkg:
      builtins.elem (lib.getName pkg) (lib.concatLists (lib.attrValues (import ../../lib/unfree-packages.nix)));
  };

  nix.settings.experimental-features = [
    "nix-command"
    "flakes"
  ];

  programs.zsh.enable = true;

  environment.systemPackages = [ pkgs.git-lfs ];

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
