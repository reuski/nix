{ inputs, ... }:
{
  flake.modules.nixos.podman =
    { config, lib, ... }:
    {
      imports = [ inputs.quadlet-nix.nixosModules.quadlet ];

      options.virtualisation.quadlet.containers = lib.mkOption {
        type = lib.types.attrsOf (
          lib.types.submodule {
            config.containerConfig = {
              autoUpdate = lib.mkDefault "registry";
              environments.TZ = lib.mkDefault config.time.timeZone;
            };
          }
        );
      };

      config.virtualisation.quadlet.autoUpdate.enable = true;
    };
}
