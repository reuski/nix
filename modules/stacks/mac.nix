{ config, inputs, ... }:
let
  inherit (config.flake.modules) generic homeManager darwin;
in
{
  flake.modules.darwin.mac =
    { config, ... }:
    {
      imports = [
        inputs.home-manager.darwinModules.home-manager
        generic.home
        generic.nix
        generic.profile
        generic.fonts
        darwin.nixpkgs
        darwin.nix
        darwin.users
        darwin.system
        darwin.apps
        darwin.tailscale
        darwin.homebrew
      ];

      home-manager.users.${config.profile.username}.imports = [
        homeManager.apps
        homeManager.macSecrets
      ];
    };
}
