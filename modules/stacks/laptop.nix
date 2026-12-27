{ config, ... }:
let
  inherit (config.flake.modules) homeManager nixos;
in
{
  flake.modules.nixos.laptop =
    { config, ... }:
    {
      imports = [
        nixos.workstation
        nixos.power
        nixos.niri
      ];

      networking.networkmanager.wifi.backend = "iwd";
      systemd.services.NetworkManager-wait-online.enable = false;

      home-manager.users.${config.profile.username}.imports = [
        homeManager.niri
        homeManager.noctalia
        homeManager.vicinae
        homeManager.gtk
      ];
    };
}
