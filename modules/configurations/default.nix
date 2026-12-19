{
  config,
  inputs,
  lib,
  ...
}:
let
  mkConfigurations =
    build: hmModule: hosts:
    lib.mapAttrs (
      name: host:
      build {
        modules = [
          hmModule
          {
            networking.hostName = lib.mkDefault name;
            home-manager = {
              useGlobalPkgs = true;
              useUserPackages = true;
              backupFileExtension = "backup";
            };
          }
          host
        ];
      }
    ) hosts;

  mkChecks =
    class:
    lib.foldlAttrs (
      checks: name: host:
      let
        inherit (host.config.nixpkgs.hostPlatform) system;
      in
      checks
      // {
        ${system} = (checks.${system} or { }) // {
          "${class}-${name}" = host.config.system.build.toplevel;
        };
      }
    ) { };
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

  config.flake = {
    nixosConfigurations =
      mkConfigurations inputs.nixpkgs.lib.nixosSystem inputs.home-manager.nixosModules.home-manager
        config.configurations.nixos;
    darwinConfigurations =
      mkConfigurations inputs.darwin.lib.darwinSystem inputs.home-manager.darwinModules.home-manager
        config.configurations.darwin;

    checks = lib.recursiveUpdate (mkChecks "nixos" config.flake.nixosConfigurations) (
      mkChecks "darwin" config.flake.darwinConfigurations
    );
  };
}
