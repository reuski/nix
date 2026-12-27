{ config, inputs, ... }:
let
  inherit (config.flake.modules) nixos;
in
{
  configurations.nixos.hiisi = {
    imports = [
      ./_disko.nix
      inputs.nixos-hardware.nixosModules.lenovo-thinkpad-t480
      ./_hardware.nix
      nixos.laptop
      ./_desktop.nix
    ];

    system.stateVersion = "26.11";
  };
}
