{ config, inputs, ... }:
let
  inherit (config.flake.modules) generic nixos;
in
{
  flake.modules.nixos.base = {
    imports = [
      inputs.disko.nixosModules.disko
      generic.nix
      generic.profile
      nixos.nixpkgs
      nixos.core
      nixos.secrets
      nixos.locale
      nixos.nix
      nixos.tailscale
    ];
  };
}
