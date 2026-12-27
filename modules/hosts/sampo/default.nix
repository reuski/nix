{ config, ... }:
let
  inherit (config.flake.modules) homeManager nixos;
in
{
  configurations.nixos.sampo =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    {
      imports = [
        ./_disko.nix
        ./_hardware.nix
        ./_network.nix
        ./_nfs.nix
        nixos.desktop
        nixos.gaming
        nixos.nix-ld
        ./_gaming.nix
        ./_audio.nix
        ./_desktop.nix
      ];

      nix.settings = {
        substituters = lib.mkAfter [ "https://cache.nixos-cuda.org" ];
        trusted-public-keys = lib.mkAfter [
          "cache.nixos-cuda.org:74DUi4Ye579gUqzH4ziL9IyiJBlDpMRn9MBN8oNan9M="
        ];
      };

      home-manager.users.${config.profile.username} = {
        imports = [
          homeManager.llama
        ];

        home.packages = [ pkgs.stable-diffusion-cpp-vulkan ];

        llama = {
          build.cudaArchitectures = "86";
          ui = true;
          models.local = {
            dedup-cache-models = true;
            cache-ram = 4096;
            cache-type-k = "q8_0";
            cache-type-v = "q8_0";
          };
        };
      };

      system.stateVersion = "26.11";
    };
}
