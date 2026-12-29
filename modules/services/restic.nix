{ config
, lib
, pkgs
, ...
}:

{
  options.services.restic.backups = lib.mkOption {
    type = lib.types.attrsOf (
      lib.types.submodule (
        { name, ... }: {
          config.package = lib.mkDefault (pkgs.writeShellScriptBin "restic" ''
            exec ${pkgs.systemd}/bin/systemd-inhibit \
              --what=sleep:shutdown --mode=block --who=restic \
              --why=${lib.escapeShellArg "Restic backup ${name}"} \
              ${lib.getExe pkgs.restic} "$@"
          '');
        }
      )
    );
  };

  config.systemd.services = lib.mkMerge (
    lib.mapAttrsToList
      (name: _: {
        # Reverse stop ordering keeps the inhibitor alive through ExecStopPost.
        "restic-backups-${name}" = {
          bindsTo = [ "restic-inhibit-${name}.service" ];
          after = [ "restic-inhibit-${name}.service" ];
        };

        "restic-inhibit-${name}" = {
          description = "Inhibit sleep and shutdown during Restic backup ${name}";
          requires = [ "systemd-logind.service" ];
          after = [ "systemd-logind.service" ];
          unitConfig.StopWhenUnneeded = true;
          serviceConfig = {
            Type = "notify";
            NotifyAccess = "all";
            ExecStart = pkgs.writeShellScript "restic-inhibit-${name}" ''
              # systemd-inhibit clears NOTIFY_SOCKET before starting its child.
              notify_socket="''${NOTIFY_SOCKET:?NOTIFY_SOCKET is not set}"
              exec ${pkgs.systemd}/bin/systemd-inhibit \
                --what=sleep:shutdown --mode=block --who=restic \
                ${lib.escapeShellArg "--why=Restic backup ${name}"} \
                ${pkgs.coreutils}/bin/env "NOTIFY_SOCKET=$notify_socket" \
                ${pkgs.systemd}/bin/systemd-notify --ready --exec \; -- \
                ${pkgs.coreutils}/bin/sleep infinity
            '';
          };
        };
      })
      config.services.restic.backups
  );
}
