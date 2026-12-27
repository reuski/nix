{
  flake.modules.nixos.degoog =
    { config, ... }:
    let
      port = 4444;
    in
    {
      proxy.services.degoog.port = port;
      media.directories."/var/lib/degoog".mode = "0750";
      virtualisation.quadlet.containers.degoog.containerConfig = {
        image = "ghcr.io/degoog-org/degoog:latest";
        publishPorts = [ "127.0.0.1:${toString port}:${toString port}" ];
        healthCmd = "curl -fsS http://127.0.0.1:${toString port}/readyz";
        healthInterval = "30s";
        healthRetries = 3;
        healthStartPeriod = "40s";
        healthTimeout = "5s";
        healthOnFailure = "kill";
        environments = config.media.containerEnv // {
          DEGOOG_DISTRUST_PROXY = "0";
        };
        volumes = [ "/var/lib/degoog:/app/data" ];
      };
    };
}
