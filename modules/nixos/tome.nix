{
  flake.modules.nixos.tome =
    { config, ... }:
    let
      port = 3001;
    in
    {
      proxy.services.tome.port = port;
      media.directories."/var/lib/tome".mode = "0750";
      virtualisation.quadlet.containers.tome.containerConfig = {
        image = "ghcr.io/masonfox/tome:latest";
        networks = [ "host" ];
        environments = config.media.containerEnv // {
          PORT = toString port;
          CALIBRE_DB_PATH = "/calibre/metadata.db";
          NEXT_PUBLIC_BASE_URL = "https://tome.${config.proxy.domain}";
        };
        volumes = [
          "/var/lib/tome:/app/data"
          "${config.services.calibre-web.options.calibreLibrary}:/calibre"
        ];
      };
    };
}
