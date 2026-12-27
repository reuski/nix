{
  flake.modules.nixos.deploy =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      cfg = config.deploy;
      port = 8090;
      cache = config.networking.hostName;
      clientConfig =
        tokenFile:
        pkgs.writeTextDir "attic/config.toml" ''
          [servers.local]
          endpoint = "http://${config.services.atticd.settings.listen}"
          token-file = "${tokenFile}"
        '';

      pipeline = pkgs.writeShellApplication {
        name = "deploy";
        runtimeInputs = with pkgs; [
          config.nix.package
          attic-client
          coreutils
          curl
          git
          gnugrep
          gnused
          jq
          nixos-rebuild
          openssh
        ];
        runtimeEnv = {
          CACHE = cache;
          ATTIC_CONFIG_HOME = clientConfig config.sops.secrets."attic/push-token".path;
          NOTIFY = cfg.notify;
          STAMP = cfg.stampPath;
        };
        text = ''
          declare -A TARGETS=(
            ${lib.concatMapAttrsStringSep "\n" (
              name: dest: "[${lib.escapeShellArg name}]=${lib.escapeShellArg dest}"
            ) cfg.targets}
          )
          WARM_HOSTS=(${lib.escapeShellArgs cfg.warm})
        ''
        + builtins.readFile ./deploy.sh;
      };
    in
    {
      options.deploy = {
        targets = lib.mkOption {
          type = lib.types.attrsOf lib.types.str;
          description = "NixOS hosts and their SSH destinations.";
        };
        warm = lib.mkOption {
          type = lib.types.nonEmptyListOf lib.types.str;
          description = "Hosts to build and cache for self-upgrade.";
        };
        stampPath = lib.mkOption {
          type = lib.types.externalPath;
          description = "Timestamp of the last successful cache warm-up.";
        };
        notify = lib.mkOption {
          type = lib.types.str;
          description = "ntfy topic URL for the deployment summary.";
        };
      };

      config = {
        sops.secrets."attic/server-token" = { };
        sops.secrets."attic/push-token" = { };

        sops.templates."atticd-env" = {
          content = ''
            ATTIC_SERVER_TOKEN_RS256_SECRET_BASE64=${config.sops.placeholder."attic/server-token"}
          '';
          restartUnits = [ "atticd.service" ];
        };

        services.atticd = {
          enable = true;
          environmentFile = config.sops.templates."atticd-env".path;
          settings = {
            listen = "127.0.0.1:${toString port}";
            api-endpoint = "https://${cache}.tail2fc4c2.ts.net:${toString port}/";
            chunking = {
              nar-size-threshold = 65536;
              min-size = 16384;
              avg-size = 65536;
              max-size = 262144;
            };
            compression.type = "zstd";
            garbage-collection = {
              interval = "12 hours";
              default-retention-period = "1 month";
            };
          };
        };

        systemd.services.attic-cache = {
          description = "Ensure ${cache} Attic cache exists";
          after = [ "atticd.service" ];
          requires = [ "atticd.service" ];
          wantedBy = [ "multi-user.target" ];
          path = [ pkgs.attic-client ];
          environment.XDG_CONFIG_HOME = clientConfig "/run/attic-cache/token";
          serviceConfig = {
            Type = "oneshot";
            RuntimeDirectory = "attic-cache";
            RuntimeDirectoryMode = "0700";
            UMask = "0077";
          };
          script = ''
            ${config.system.path}/bin/atticd-atticadm make-token --sub bootstrap --validity 5m \
              --pull ${cache} --push ${cache} --create-cache ${cache} --configure-cache ${cache} > "$RUNTIME_DIRECTORY/token"
            attic cache info local:${cache} >/dev/null 2>&1 || attic cache create local:${cache} --public
          '';
        };

        environment.systemPackages = [ pkgs.attic-client ];

        proxy.services.attic.port = port;

        systemd.services.nixos-upgrade.after = [ "deploy.service" ];
        systemd.services.deploy = {
          description = "Build, cache, and deploy host closures";
          after = [
            "network-online.target"
            "tailscaled.service"
            "atticd.service"
            "attic-cache.service"
          ];
          wants = [ "network-online.target" ];
          serviceConfig = {
            Type = "oneshot";
            Environment = "HOME=/root";
            StateDirectory = "deploy";
            RuntimeDirectory = "deploy";
            RuntimeDirectoryMode = "0700";
            TimeoutStartSec = "4h";
            ExecStart = lib.getExe pipeline;
          };
        };
        systemd.timers.deploy = {
          wantedBy = [ "timers.target" ];
          timerConfig = {
            OnCalendar = "02:00";
            Persistent = true;
          };
        };
      };
    };
}
