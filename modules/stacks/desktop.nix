{ config, ... }:
let
  inherit (config.flake.modules) homeManager nixos;
in
{
  flake.modules.nixos.desktop =
    { config, ... }:
    {
      imports = [
        nixos.workstation
        nixos.metal
        nixos.plasma
      ];

      home-manager.users.${config.profile.username}.imports = [ homeManager.plasma ];
    };
}
