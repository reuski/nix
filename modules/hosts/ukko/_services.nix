{
  config,
  lib,
  pkgs,
  ...
}:
let
  tsHost = "ukko.tail2fc4c2.ts.net";
  linkdingDataDir = config.services.linkding.dataDir;
  linkdingBackup = "${linkdingDataDir}/backup.sqlite3";
  linkdingBackupTemp = "${linkdingBackup}.tmp";
  bandcampDir = "${config.media.libraryDir}/bandcamp";
  bandcampStateDir = "/var/lib/bandcampsync";
  ntfy = config.proxy.services.ntfy;
  ntfyUrl = "http://${config.services.ntfy-sh.settings.listen-http}";
in
{
  media.gid = 996;

  jellyfin = {
    admin.passwordFile = config.sops.secrets."jellyfin/admin-password".path;
    libraries = [
      {
        name = "Movies";
        type = "movies";
        paths = [ "${config.media.libraryDir}/movies" ];
      }
      {
        name = "Series";
        type = "tvshows";
        paths = [ "${config.media.libraryDir}/series" ];
      }
    ];
  };

  services.navidrome.environmentFile = config.sops.templates."navidrome-env".path;
  services.murmur.environmentFile = config.sops.templates."mumble-env".path;
  virtualisation.quadlet.containers.degoog.containerConfig.environmentFiles = [
    config.sops.templates."degoog-env".path
  ];

  services.actual = {
    enable = true;
    settings = {
      hostname = "127.0.0.1";
      port = 5006;
      trustedProxies = [ "127.0.0.1/32" ];
    };
  };

  services.linkding.enable = true;

  services.skaldi.openFirewall = false;

  trek = {
    url = "https://${tsHost}:${toString config.tailnet.services.trek.https}";
    allowedOrigins = [
      config.trek.url
      "https://${config.proxy.services.trek.domain}"
    ];
    environmentFile = config.sops.templates."trek-env".path;
  };

  services.vaultwarden = {
    config.DOMAIN = "https://${tsHost}:${toString config.tailnet.services.vaultwarden.https}";
    environmentFile = config.sops.templates."vaultwarden-env".path;
  };

  deploy = {
    stampPath = "/var/lib/heimdash/attic-primed";
    notify = "${ntfyUrl}/updates";
    targets.shodan = "root@deploy-shodan";
    warm = [
      "sampo"
      "hiisi"
    ];
  };

  alerts.ntfy = "${ntfyUrl}/alerts";

  backup = {
    notify = config.alerts.ntfy;
    stampPath = "/var/lib/heimdash/backup-stamp";
  };

  services.restic.backups.ukko = {
    repository = "rclone:filen:nixbackup/ukko";
    passwordFile = config.sops.secrets."backup/restic-password".path;
    rcloneConfigFile = config.sops.secrets."backup/rclone-conf".path;
    paths = [
      config.services.vaultwarden.backupDir
      "/var/lib/private/actual"
      linkdingBackup
      "${linkdingDataDir}/secretkey.txt"
      "${linkdingDataDir}/assets"
      "/var/lib/jellyfin"
      "/var/lib/audiobookshelf"
      "/var/lib/bandcampsync"
      "/var/lib/navidrome"
      "/var/lib/home-assistant"
      "/var/lib/sonarr"
      "/var/lib/radarr"
      "/var/lib/lidarr"
      "/var/lib/prowlarr"
      "/var/lib/sabnzbd"
      "/var/lib/qbittorrent"
      "/var/lib/maintainerr"
      "/var/lib/calibre-web"
      "/var/lib/tome"
      "/var/lib/degoog"
      "/var/lib/trek/data"
      "/var/lib/trek/uploads"
      "/var/lib/valheim/backups"
      config.services.calibre-web.options.calibreLibrary
      "/var/lib/murmur"
    ];
    exclude = [
      "/var/lib/jellyfin/core.[0-9]*"
      "/var/lib/jellyfin/log"

      "/var/lib/navidrome/artwork"
      "/var/lib/navidrome/cache"

      "/var/lib/sonarr/logs"
      "/var/lib/sonarr/logs.db"
      "/var/lib/sonarr/logs.db-*"
      "/var/lib/sonarr/MediaCover"
      "/var/lib/radarr/logs"
      "/var/lib/radarr/logs.db"
      "/var/lib/radarr/logs.db-*"
      "/var/lib/radarr/MediaCover"
      "/var/lib/lidarr/logs"
      "/var/lib/lidarr/logs.db"
      "/var/lib/lidarr/logs.db-*"
      "/var/lib/lidarr/MediaCover"
      "/var/lib/prowlarr/logs"
      "/var/lib/prowlarr/logs.db"
      "/var/lib/prowlarr/logs.db-*"
      "/var/lib/prowlarr/MediaCover"

      "/var/lib/sabnzbd/logs"
      "/var/lib/qbittorrent/qBittorrent/logs"
      "/var/lib/qbittorrent/qBittorrent/GeoDB"

      "/var/lib/home-assistant/.cache"
      "/var/lib/home-assistant/home-assistant.log*"

      "/var/lib/degoog/indexer"
    ];
    backupPrepareCommand = ''
      set -eu
      for backupRoot in ${lib.escapeShellArgs config.services.restic.backups.ukko.paths}; do
        if [ -L "$backupRoot" ]; then
          echo "Backup root is a symlink (restic will not follow it): $backupRoot" >&2
          exit 1
        fi
      done
      ${lib.getExe' pkgs.coreutils "rm"} -f ${linkdingBackupTemp}
      ${lib.getExe pkgs.sqlite} ${linkdingDataDir}/db.sqlite3 ".backup '${linkdingBackupTemp}'"
      ${lib.getExe' pkgs.coreutils "mv"} -f ${linkdingBackupTemp} ${linkdingBackup}
      ${lib.getExe' pkgs.coreutils "chown"} --reference=${linkdingDataDir}/db.sqlite3 ${linkdingBackup}
      ${lib.getExe' pkgs.coreutils "chmod"} --reference=${linkdingDataDir}/db.sqlite3 ${linkdingBackup}
    '';
  };

  systemd.services.linkding-setup.serviceConfig.EnvironmentFile = lib.mkAfter [
    config.sops.templates."linkding-env".path
  ];

  systemd.services.restic-backups-ukko = {
    after = [
      "linkding-setup.service"
      "backup-vaultwarden.service"
    ];
    requires = [ "backup-vaultwarden.service" ];
    wants = [ "linkding.service" ];
  };

  systemd.services.backup-vaultwarden.onFailure = [ "backup-notify.service" ];

  systemd.services.bandcampsync = {
    description = "Sync Bandcamp purchases into the Lidarr import staging dir";
    after = [ "network-online.target" ];
    wants = [ "network-online.target" ];
    serviceConfig = {
      Type = "oneshot";
      User = config.media.user;
      Group = config.media.group;
      UMask = "0002";
      TimeoutStartSec = "6h";
      ExecStartPre = "${lib.getExe' pkgs.coreutils "touch"} ${bandcampStateDir}/ignores.txt";
      ExecStart = "${lib.getExe pkgs.bandcampsync} --cookies ${
        config.sops.secrets."bandcamp/cookies".path
      } --directory ${bandcampDir} --ignore-file ${bandcampStateDir}/ignores.txt --skip-item-index --temp-dir ${bandcampDir}/.tmp";
    };
  };

  systemd.timers.bandcampsync = {
    wantedBy = [ "timers.target" ];
    timerConfig = {
      OnCalendar = "*-*-* 03:00:00";
      RandomizedDelaySec = "1h";
      Persistent = true;
    };
  };

  media.directories = {
    ${bandcampDir} = { };
    "${bandcampDir}/.tmp" = {
      mode = "0700";
    };
    ${bandcampStateDir} = {
      mode = "0750";
    };
  };

  qbittorrent.region = "ro";

  valheim = {
    name = "Lintukoto";
    world = "Lintukoto";
    crossplay = false;
    public = true;
    statusPort = 2459;
    environmentFile = config.sops.templates."valheim-env".path;
    modifiers = {
      resources = "more";
      deathpenalty = "casual";
      portals = "casual";
      raids = "muchless";
    };
    saveInterval = 600;
  };

  services.ntfy-sh = {
    enable = true;
    settings = {
      base-url = "https://${ntfy.domain}";
      listen-http = "${ntfy.host}:${toString ntfy.port}";
      behind-proxy = true;
      cache-file = "/var/lib/ntfy-sh/cache.db";
      cache-duration = "72h";
    };
  };
}
