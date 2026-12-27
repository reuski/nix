{
  flake.modules.nixos.servarr =
    { config, lib, ... }:
    let
      inherit (config) media;
      apps = {
        sonarr.port = 8989;
        radarr.port = 7878;
        lidarr.port = 8686;
        prowlarr.port = 9696;
      };

      rootFolders = [
        "${media.libraryDir}/movies"
        "${media.libraryDir}/series"
        "${media.libraryDir}/music"
      ];
    in
    {
      proxy.services = apps;
      media.directories =
        lib.genAttrs rootFolders (_: { })
        // lib.mapAttrs' (name: _: lib.nameValuePair "/var/lib/${name}" { mode = "0750"; }) apps;

      virtualisation.quadlet.containers =
        lib.mapAttrs (name: _: {
          containerConfig = {
            image = "lscr.io/linuxserver/${name}:latest";
            networks = [ "host" ];
            environments = media.containerEnv;
            volumes = [
              "/var/lib/${name}:/config"
              "${media.libraryDir}:${media.libraryDir}"
            ];
          };
        }) apps
        // {
          flaresolverr.containerConfig = {
            image = "ghcr.io/flaresolverr/flaresolverr:latest";
            networks = [ "host" ];
            environments.LOG_LEVEL = "info";
          };
        };
    };
}
