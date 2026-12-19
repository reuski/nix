{ config, ... }:
let
  inherit (config.flake.modules) homeManager nixos;
in
{
  flake.modules.nixos.laptop =
    { config, ... }:
    {
      imports = [
        nixos.base
        nixos.boot
        nixos.networkmanager
        nixos.users
        nixos.audio
        nixos.power
        nixos.fonts
        nixos.niri
        nixos.workstation
      ];

      networking.networkmanager.wifi.backend = "iwd";

      home-manager.users.${config.profile.username} = {
        imports = [ homeManager.laptop ];
        profile = config.profile;
      };
    };

  flake.modules.homeManager.laptop = {
    imports = [
      homeManager.base
      homeManager.packages
      homeManager.xdg
      homeManager.wallpaper
      homeManager.niri
      homeManager.noctalia
      homeManager.vicinae
      homeManager.gtk
    ];
  };
}
