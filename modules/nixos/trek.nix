{
  flake.modules.nixos.trek =
    {
      config,
      lib,
      ...
    }:
    let
      cfg = config.trek;
      containerPort = 3000;
      stateDir = "/var/lib/trek";
      inherit (lib)
        mkOption
        types
        ;
    in
    {
      options.trek = {
        port = mkOption {
          type = types.port;
          default = 3002;
          description = "Loopback backend port.";
        };
        url = mkOption {
          type = types.str;
          description = "Canonical HTTPS URL used for cookies and generated links.";
        };
        allowedOrigins = mkOption {
          type = types.listOf types.str;
          default = [ cfg.url ];
          description = "HTTPS origins allowed to access TREK.";
        };
        environmentFile = mkOption {
          type = types.externalPath;
          description = "SOPS-provided environment file containing ENCRYPTION_KEY.";
        };
      };

      config = {
        proxy.services.trek.port = cfg.port;
        media.directories = lib.genAttrs [ "${stateDir}/data" "${stateDir}/uploads" ] (_: {
          mode = "0750";
          owner = "1000";
          group = "1000";
        });

        virtualisation.quadlet.containers.trek.containerConfig = {
          image = "docker.io/mauriceboe/trek:latest";
          publishPorts = [ "127.0.0.1:${toString cfg.port}:${toString containerPort}" ];
          readOnly = true;
          noNewPrivileges = true;
          dropCapabilities = [ "ALL" ];
          addCapabilities = [
            "CHOWN"
            "SETUID"
            "SETGID"
          ];
          tmpfses = [ "/tmp:noexec,nosuid,size=128m" ];
          healthCmd = "wget -qO- http://127.0.0.1:${toString containerPort}/api/health || exit 1";
          healthInterval = "30s";
          healthTimeout = "5s";
          healthRetries = 3;
          healthStartPeriod = "15s";
          environments = {
            NODE_ENV = "production";
            PORT = toString containerPort;
            APP_URL = cfg.url;
            ALLOWED_ORIGINS = lib.concatStringsSep "," cfg.allowedOrigins;
            FORCE_HTTPS = "true";
            TRUST_PROXY = "1";
          };
          environmentFiles = [ cfg.environmentFile ];
          volumes = [
            "${stateDir}/data:/app/data"
            "${stateDir}/uploads:/app/uploads"
          ];
        };
      };
    };
}
