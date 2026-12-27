{
  flake.modules.nixos.backup =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      cfg = config.backup;
      host = config.networking.hostName;

      notifier = pkgs.writeShellApplication {
        name = "backup-notify";
        runtimeInputs = [ pkgs.curl ];
        text = ''curl -fsS -H "Priority: high" --data-raw "${host} // BACKUP OR CHECK FAILED" "${cfg.notify}" || true'';
      };

      stamper = pkgs.writeShellApplication {
        name = "backup-stamp";
        runtimeInputs = [ pkgs.coreutils ];
        text = ''
          mkdir -p "$(dirname "${cfg.stampPath}")"
          date -u +%s > "${cfg.stampPath}"
        '';
      };
    in
    {
      options.backup = {
        notify = lib.mkOption {
          type = lib.types.str;
          description = "ntfy topic URL for failed backups and checks.";
        };
        stampPath = lib.mkOption {
          type = lib.types.externalPath;
          description = "Timestamp of the last successful backup.";
        };
      };

      config = {
        services.restic.backups.${host} = {
          initialize = true;
          extraBackupArgs = [
            "--retry-lock=30m"
            "--cleanup-cache"
          ];
          pruneOpts = [
            "--group-by host"
            "--keep-within 1d"
            "--keep-daily 7"
            "--keep-weekly 4"
            "--keep-monthly 3"
            "--retry-lock=30m"
          ];
          runCheck = true;
          checkOpts = [
            "--retry-lock=30m"
            "--cleanup-cache"
          ];
          timerConfig = {
            OnCalendar = "*-*-* 0/4:00:00";
            Persistent = true;
            RandomizedDelaySec = "30min";
          };
        };

        services.restic.backups."${host}-check" = {
          inherit (config.services.restic.backups.${host})
            repository
            passwordFile
            rcloneConfigFile
            ;
          createWrapper = false;
          runCheck = true;
          checkOpts = [
            "--retry-lock=30m"
            "--cleanup-cache"
            "--read-data"
          ];
          timerConfig = {
            OnCalendar = "Sun 05:30:00";
            Persistent = true;
            RandomizedDelaySec = "30min";
          };
        };

        systemd.services = {
          "restic-backups-${host}" = {
            serviceConfig.ExecStartPost = lib.getExe stamper;
            onFailure = [ "backup-notify.service" ];
          };
          "restic-backups-${host}-check".onFailure = [ "backup-notify.service" ];
          backup-notify = {
            description = "Notify ntfy on backup or check failure";
            serviceConfig = {
              Type = "oneshot";
              ExecStart = lib.getExe notifier;
            };
          };
        };
      };
    };
}
