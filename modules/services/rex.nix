{ config
, lib
, pkgs
, ...
}:

let
  cfg = config.services.rex;
  hasGraphical = config.display.gnome.enable || config.display.driftwm.enable;
in

{
  options.services.rex = {
    client = {
      little-arms = {
        enable = lib.mkOption {
          type = lib.types.bool;
          default = hasGraphical;
          defaultText = lib.literalExpression "config.display.gnome.enable || config.display.driftwm.enable";
          description = "Whether to install Little Arms (native Qt Wayland Linux GUI client for Rex).";
        };
      };
    };
  };

  config = lib.mkMerge [
    (lib.mkIf (cfg.enable || cfg.loginServer.enable) {
      # Default login server accounts configuration for Tailscale identity mapping
      services.rex.loginServer.accounts = lib.mkIf cfg.loginServer.enable (lib.mkDefault {
        dom.principals = [ "tailscale:dominic.egginton@gmail.com" ];
        root.principals = [ "tailscale:dominic.egginton@gmail.com" ];
      });

      services.rex.loginServer.defaults = lib.mkIf cfg.loginServer.enable (lib.mkDefault {
        "tailscale:dominic.egginton@gmail.com" = "dom";
      });

      # Persistent storage for Rex state if impermanence is enabled
      environment.persistence."/persist" = lib.mkIf config.impermanence.enable {
        directories = lib.mkMerge [
          (lib.mkIf cfg.enable [ "/var/lib/rex" ])
          (lib.mkIf cfg.loginServer.enable [ "/etc/rex" ])
        ];
      };

      # Network topology visualizer metadata
      topology.self = {
        services.rex = {
          name = "Rex Terminal Server";
          details.mode.text = if cfg.loginServer.enable then "login-server" else "shared";
        };
      };
    })

    (lib.mkIf (cfg.client.little-arms.enable && pkgs ? little-arms && pkgs.little-arms != null) {
      # environment.systemPackages = [ pkgs.little-arms ];
    })
  ];
}
