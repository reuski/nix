{ config, ... }:
let
  inherit (config.flake.modules) homeManager nixos;
in
{
  flake.modules.nixos.desktop =
    { config, ... }:
    {
      imports = [
        nixos.base
        nixos.boot
        nixos.metal
        nixos.networkmanager
        nixos.users
        nixos.audio
        nixos.fonts
        nixos.plasma
        nixos.workstation
      ];

      home-manager.users.${config.profile.username} = {
        imports = [ homeManager.desktop ];
        profile = config.profile;
      };
    };

  flake.modules.homeManager.desktop = {
    imports = [
      homeManager.base
      homeManager.packages
      homeManager.xdg
      homeManager.wallpaper
      homeManager.plasma
    ];
  };
}
