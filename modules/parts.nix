{ inputs, ... }:
{
  imports = [
    inputs.flake-parts.flakeModules.modules
    inputs.flake-parts.flakeModules.touchup
  ];

  systems = [
    "x86_64-linux"
    "aarch64-darwin"
  ];

  touchup.attr.modules.enable = false;
}
