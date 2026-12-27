{ config, ... }:
let
  inherit (config.flake.modules) nixos;
in
{
  configurations.nixos.ukko = {
    imports = [
      ./_disko.nix
      ./_hardware.nix
      ./_network.nix
      ./_nfs.nix
      ./_dns.nix
      ./_secrets.nix
      ./_services.nix
      ./_audio.nix
      ./_heimdash.nix
      ./_proxy.nix
      nixos.boot
      nixos.server
      nixos.metal
      nixos.github
      nixos.proxy
      nixos.tailnet
      nixos.podman
      nixos.heimdash
      nixos.media
      nixos.jellyfin
      nixos.audiobookshelf
      nixos.navidrome
      nixos.calibre
      nixos.tome
      nixos.trek
      nixos.maintainerr
      nixos.servarr
      nixos.degoog
      nixos.qbittorrent
      nixos.sabnzbd
      nixos.hass
      nixos.vaultwarden
      nixos.valheim
      nixos.mumble
      nixos.skaldi
      nixos.deploy
      nixos.alerts
      nixos.backup
    ];

    system.stateVersion = "26.11";
  };
}
