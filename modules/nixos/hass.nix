{
  flake.modules.nixos.hass =
    { pkgs, ... }:
    let
      configuration = pkgs.writeText "home-assistant-configuration.yaml" ''
        default_config:

        frontend:
          themes: !include_dir_merge_named themes

        automation: !include automations.yaml
        script: !include scripts.yaml
        scene: !include scenes.yaml
      '';
    in
    {
      proxy.services.hass.port = 8123;
      media.directories."/var/lib/home-assistant" = {
        mode = "0750";
        owner = "root";
        group = "root";
      };
      virtualisation.quadlet.containers.hass.containerConfig = {
        image = "ghcr.io/home-assistant/home-assistant:stable";
        networks = [ "host" ];
        volumes = [
          "/var/lib/home-assistant:/config"
          "${configuration}:/config/configuration.yaml:ro"
        ];
      };
    };
}
