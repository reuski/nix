{ config, ... }:
let
  inherit (config.flake.modules) nixos;
in
{
  flake.modules.nixos.server = { config, ... }: {
    sops.defaultSopsFile = ../../secrets + "/${config.networking.hostName}.yaml";

    imports = [
      nixos.base
      nixos.headless
      nixos.networkd
      nixos.ssh
      nixos.hardening
      nixos.vim
    ];
  };
}
