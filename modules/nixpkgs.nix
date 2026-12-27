{
  config,
  inputs,
  ...
}:
let
  settings = {
    overlays = [ config.flake.overlays.default ];
    config.allowUnfree = true;
  };
in
{
  perSystem =
    { system, ... }:
    {
      _module.args.pkgs = import inputs.nixpkgs (settings // { inherit system; });
    };

  flake.modules.nixos.nixpkgs.nixpkgs = settings;

  flake.modules.darwin.nixpkgs.nixpkgs = settings // {
    overlays = settings.overlays ++ [
      (_: prev: {
        zig_0_16 = prev.zig_0_16.overrideAttrs (
          prev.lib.optionalAttrs (prev.lib.versionAtLeast prev.stdenv.cc.version "23") {
            NIX_CFLAGS_COMPILE = "-Wno-error=incompatible-pointer-types";
          }
        );
      })
    ];
  };
}
