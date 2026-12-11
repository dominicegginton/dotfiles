{ config
, lib
, pkgs
, ...
}:

let
  cfg = config.services.taildrive;

  shareModule = lib.types.submodule (
    { name, ... }: {
      options = {
        name = lib.mkOption {
          type = lib.types.str;
          default = name;
          description = "Name of the Taildrive share. Defaults to the attribute name.";
        };
        path = lib.mkOption {
          type = lib.types.str;
          description = "Local filesystem path to share.";
        };
        user = lib.mkOption {
          type = lib.types.nullOr lib.types.str;
          default = null;
          description = "User owner of the shared directory if created automatically.";
        };
        group = lib.mkOption {
          type = lib.types.nullOr lib.types.str;
          default = null;
          description = "Group owner of the shared directory if created automatically.";
        };
        mode = lib.mkOption {
          type = lib.types.str;
          default = "0777";
          description = "Permissions mode for the shared directory if created automatically.";
        };
      };
    }
  );
in

{
  options.services.taildrive = {
    enable = lib.mkEnableOption "Taildrive file sharing service";

    shares = lib.mkOption {
      type = lib.types.attrsOf (
        lib.types.coercedTo lib.types.str (p: { path = p; }) shareModule
      );
      default = { };
      description = ''
        Attrset of Taildrive shares to export over Tailscale.
      '';
      example = lib.literalExpression ''
        {
          drive = {
            path = "/mnt/data/taildrive";
            user = "dom";
            group = "users";
            mode = "0755";
          };
        }
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion = config.services.tailscale.enable;
        message = "services.tailscale.enable must be set to true for services.taildrive";
      }
    ];

    # Systemd service to configure Taildrive shares
    systemd.services.taildrive = {
      description = "Tailscale Taildrive Share Manager";
      after = [ "network-online.target" "tailscaled.service" ];
      wants = [ "network-online.target" "tailscaled.service" ];
      wantedBy = [ "multi-user.target" ];
      serviceConfig = {
        Type = "oneshot";
        RemainAfterExit = true;
      };
      script =
        let
          tailscale = "${pkgs.tailscale}/bin/tailscale";
          shareCmds = lib.concatMapStringsSep "\n"
            (share: ''
              PATH_DIR="${share.path}"
              mkdir -p "$PATH_DIR"
              ${lib.optionalString (share.user != null) ''chown -R ${share.user}${lib.optionalString (share.group != null) ":${share.group}"} "$PATH_DIR"''}
              ${lib.optionalString (share.group != null && share.user == null) ''chgrp -R ${share.group} "$PATH_DIR"''}
              chmod -R ${share.mode} "$PATH_DIR"
              echo "Sharing Taildrive '${share.name}' at '$PATH_DIR'..."
              ${tailscale} drive share "${share.name}" "$PATH_DIR"
            '')
            (builtins.attrValues cfg.shares);
        in
        ''
          # Wait for tailscaled to be operational
          until ${tailscale} status >/dev/null 2>&1; do
            echo "Waiting for tailscaled to be ready..."
            sleep 2
          done

          ${shareCmds}

          # Remove any unmanaged shares
          CONFIGURED_SHARES=" ${lib.concatMapStringsSep " " (s: s.name) (builtins.attrValues cfg.shares)} "
          for existing in $(${tailscale} drive list 2>/dev/null | tail -n +3 | awk '{print $1}'); do
            if [ -n "$existing" ]; then
              case "$CONFIGURED_SHARES" in
                *" $existing "*)
                  ;;
                *)
                  echo "Unsharing unmanaged Taildrive share '$existing'..."
                  ${tailscale} drive unshare "$existing" || true
                  ;;
              esac
            fi
          done
        '';
    };

    # Topology metadata
    topology.self = {
      services.taildrive = {
        name = "Taildrive (WebDAV)";
        details.listen.text = "http://100.100.100.100:8080";
      };
    };
  };
}
