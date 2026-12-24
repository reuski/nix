{
  config,
  lib,
  pkgs,
  ...
}:
{
  web = {
    sites.reuski-dev = {
      domain = "reuski.dev";
      aliases = [ "www.reuski.dev" ];
      package = pkgs.web-reuski-dev;
      extraConfig = ''
        @atprotoDid path /.well-known/atproto-did
        respond @atprotoDid "did:plc:igxk22uwwycyvrhxxwz2zevj" 200
      '';
    };

    services = {
      beebud = {
        domain = "beebud.buzz";
        aliases = [ "www.beebud.buzz" ];
        package = pkgs.web-beebud;
        port = 3001;
        envFile = config.sops.secrets."web/beebud/env".path;
      };

      wahuu-games = {
        domain = "wahuu.games";
        aliases = [ "www.wahuu.games" ];
        package = pkgs.web-wahuu-games;
        port = 3000;
        envFile = config.sops.secrets."web/wahuu-games/env".path;
      };

      juttu = {
        package = pkgs.web-juttu;
        port = 3003;
        envFile = config.sops.secrets."web/juttu/env".path;
      };

      hevi-live = {
        domain = "hevi.live";
        package = pkgs.web-hevi-live;
        port = 3004;
      };
    };
  };

  systemd.services.web-beebud.environment.ORIGIN = "https://${config.web.services.beebud.domain}";

  systemd.services.sync-hevi-live = {
    description = "Sync hevi.live gig sources";
    after = [ "network-online.target" ];
    wants = [ "network-online.target" ];
    serviceConfig = {
      Type = "oneshot";
      User = config.web.user;
      Group = config.web.group;
      StateDirectory = "web/hevi-live";
      WorkingDirectory = "/var/lib/web/hevi-live";
      Environment = "HOME=/var/lib/web/hevi-live";
      EnvironmentFile = "-${config.sops.templates."hevi-live-decision-env".path}";
      NoNewPrivileges = true;
      ProtectSystem = "strict";
      ProtectHome = true;
      PrivateTmp = true;
      TimeoutStartSec = "1h";
      ExecStart = "${lib.getExe' config.web.services.hevi-live.package "sync-hevi-live"} --live";
    };
  };

  systemd.timers.sync-hevi-live = {
    wantedBy = [ "timers.target" ];
    timerConfig = {
      OnCalendar = "daily";
      Persistent = true;
    };
  };

  tailnet.services.juttu.port = config.web.services.juttu.port;

  systemd.services.web-juttu.serviceConfig.RestrictAddressFamilies = lib.mkForce [
    "AF_INET"
    "AF_UNIX"
  ];

  sops.secrets = {
    "web/beebud/env" = {
      owner = config.web.user;
      group = config.web.group;
      mode = "0400";
      restartUnits = [ "web-beebud.service" ];
    };
    "web/wahuu-games/env" = {
      owner = config.web.user;
      group = config.web.group;
      mode = "0400";
      restartUnits = [ "web-wahuu-games.service" ];
    };
    "web/juttu/env" = {
      owner = config.web.user;
      group = config.web.group;
      mode = "0400";
      restartUnits = [ "web-juttu.service" ];
    };
    "web/hevi-live/decision-api-key" = { };
  };

  sops.templates."hevi-live-decision-env".content = "DECISION_API_KEY=${
    config.sops.placeholder."web/hevi-live/decision-api-key"
  }";
}
