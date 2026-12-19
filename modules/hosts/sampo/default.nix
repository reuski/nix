{ config, inputs, ... }:
let
  inherit (config.flake.modules) homeManager nixos;
in
{
  configurations.nixos.sampo.module =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    {
      imports = [
        inputs.disko.nixosModules.disko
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
          homeManager.dev
          homeManager.llama
        ];

        home.packages = [ pkgs.stable-diffusion-cpp-vulkan ];

        llama = {
          build.cudaArchitectures = "86";
          ui = true;
          models.local = {
            dedup-cache-models = true;
            hf-repo = "unsloth/Inkling-2-Mini-GGUF:UD-Q4_K_XL";
            mmproj-url = "https://huggingface.co/unsloth/Inkling-2-Mini-GGUF/resolve/main/mmproj-F16.gguf";
            ctx-size = 131072;
            cache-type-k = "q8_0";
            cache-type-v = "q8_0";
            cache-ram = 0;
            temp = 1;
            top-p = 1;
            top-k = 0;
            min-p = 0;
            spec-type = "draft-dspark";
            spec-draft-n-max = 3;
          };
        };
      };

      system.stateVersion = "26.11";
    };
}
