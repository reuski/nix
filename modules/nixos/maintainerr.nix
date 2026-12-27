{
  flake.modules.nixos.maintainerr =
    { config, ... }:
    let
      inherit (config) media;
      port = 6246;
    in
    {
      proxy.services.maintainerr.port = port;
      media.directories."/var/lib/maintainerr".mode = "0750";
      virtualisation.quadlet.containers.maintainerr.containerConfig = {
        image = "ghcr.io/maintainerr/maintainerr:latest";
        user = "${toString media.uid}:${toString media.gid}";
        networks = [ "host" ];
        environments = {
          UI_HOSTNAME = "127.0.0.1";
          UI_PORT = toString port;
        };
        volumes = [ "/var/lib/maintainerr:/opt/data" ];
      };
    };
}
