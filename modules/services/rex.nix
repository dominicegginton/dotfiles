{ config
, lib
, pkgs
, ...
}:

let
  cfg = config.services.rex;
in

{
  options.services.rex = {
    enable = lib.mkEnableOption "Rex terminal multiplexer and session server";

    package = lib.mkOption {
      type = lib.types.package;
      default = pkgs.rex;
      defaultText = lib.literalExpression "pkgs.rex";
      description = "The Rex package to install and use.";
    };

    user = lib.mkOption {
      type = lib.types.str;
      default = "dom";
      description = "Primary user account for the Rex personal server instance.";
    };

    mode = lib.mkOption {
      type = lib.types.enum [ "user" "shared" "login-server" ];
      default = "user";
      description = "Operation mode for the Rex server daemon (user, shared, or login-server).";
    };
  };

  config = lib.mkIf cfg.enable {
    # Install Rex CLI and server binaries system-wide
    environment.systemPackages = [ cfg.package ];

    # Mode 'user': personal background daemon for user sessions
    systemd = {
      user.services.rex = lib.mkIf (cfg.mode == "user") {
        description = "Rex Terminal Multiplexer Personal Server";
        documentation = [ "https://www.superlogical.com/rex/docs/what-is-rex" ];
        after = [ "network.target" ];
        wantedBy = [ "default.target" ];
        serviceConfig = {
          Type = "forking";
          ExecStart = "${cfg.package}/bin/rex server start";
          Restart = "on-failure";
          RestartSec = "2s";
        };
      };

      # Mode 'shared': system-wide shared Rex server
      services.rex = lib.mkIf (cfg.mode == "shared") {
        description = "Rex Terminal Multiplexer Shared Server";
        documentation = [ "https://www.superlogical.com/rex/docs/what-is-rex" ];
        after = [ "network-online.target" ];
        wants = [ "network-online.target" ];
        wantedBy = [ "multi-user.target" ];
        serviceConfig = {
          Type = "forking";
          User = "rex";
          Group = "rex";
          ExecStart = "${cfg.package}/bin/rex server start";
          Restart = "on-failure";
          RuntimeDirectory = "rex";
        };
      };
    };

    users.users.rex = lib.mkIf (cfg.mode == "shared") {
      isSystemUser = true;
      group = "rex";
      home = "/var/lib/rex";
      createHome = true;
    };
    users.groups.rex = lib.mkIf (cfg.mode == "shared") { };

    # Mode 'login-server': multi-tenant Rex login server
    systemd.services.rex-login-server = lib.mkIf (cfg.mode == "login-server") {
      description = "Rex Terminal Multiplexer Login Server";
      documentation = [ "https://www.superlogical.com/rex/docs/what-is-rex" ];
      after = [ "network-online.target" ];
      wants = [ "network-online.target" ];
      wantedBy = [ "multi-user.target" ];
      serviceConfig = {
        Type = "simple";
        ExecStart = "${cfg.package}/bin/rex login-server";
        Restart = "on-failure";
        RuntimeDirectory = "rex";
      };
    };

    # Persistent storage for Rex state if impermanence is enabled
    environment.persistence."/persist" = lib.mkIf config.impermanence.enable {
      directories = lib.mkMerge [
        (lib.mkIf (cfg.mode == "shared") [ "/var/lib/rex" ])
      ];
    };

    # Network topology visualizer metadata
    topology.self = {
      services.rex = {
        name = "Rex Terminal Server";
        details.mode.text = cfg.mode;
      };
    };
  };
}
