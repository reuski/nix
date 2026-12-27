{
  config,
  inputs,
  lib,
  ...
}:
let
  mkConfigurations =
    build:
    lib.mapAttrs (
      name: host:
      build {
        modules = [
          { networking.hostName = name; }
          host
        ];
      }
    );

  hostChecks =
    system: class:
    lib.concatMapAttrs (
      name: host:
      lib.optionalAttrs (host.config.nixpkgs.hostPlatform.system == system) {
        "${class}-${name}" = host.config.system.build.toplevel;
      }
    );
in
{
  options.configurations = lib.genAttrs [ "nixos" "darwin" ] (
    class:
    lib.mkOption {
      type = lib.types.lazyAttrsOf lib.types.deferredModule;
      default = { };
      description = "${class} host modules.";
    }
  );

  config = {
    flake = {
      nixosConfigurations = mkConfigurations inputs.nixpkgs.lib.nixosSystem config.configurations.nixos;
      darwinConfigurations = mkConfigurations inputs.darwin.lib.darwinSystem config.configurations.darwin;
    };

    perSystem = { system, ... }: {
      checks =
        hostChecks system "nixos" config.flake.nixosConfigurations
        // hostChecks system "darwin" config.flake.darwinConfigurations;
    };
  };
}
