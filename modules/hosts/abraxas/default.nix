{ config, ... }:
let
  inherit (config.flake.modules) darwin homeManager;
in
{
  configurations.darwin.abraxas.module =
    { config, pkgs, ... }:
    {
      imports = [
        darwin.mac
        ./_colima.nix
        ./_desktop.nix
        ./_vanta.nix
      ];

      networking.hostName = "abraxas";
      networking.computerName = "abraxas";
      networking.localHostName = "abraxas";

      nixpkgs.hostPlatform = "aarch64-darwin";

      profile.email = "sami@valohai.com";

      home-manager.users.${config.profile.username} = {
        imports = [
          homeManager.dev
          homeManager.llama
          homeManager.rex
          homeManager.sorvi
        ];

        home.packages = with pkgs; [
          claude-code
          codex
          antigravity-cli
        ];

        llama.models = {
          local = {
            hf-repo = "unsloth/Inkling-2-Mini-GGUF:UD-Q8_K_XL";
            mmproj-url = "https://huggingface.co/unsloth/Inkling-2-Mini-GGUF/resolve/main/mmproj-F16.gguf";
            ctx-size = 65536;
            cache-ram = 0;
            temp = 1;
            top-p = 1;
            top-k = 0;
            min-p = 0;
            spec-type = "draft-dspark";
            spec-draft-n-max = 3;
          };
          clef = {
            hf = "ggml-org/Clef-Flash-GGUF:Q8_0";
            mmproj-url = "https://huggingface.co/ggml-org/Clef-Flash-GGUF/resolve/main/mmproj-Clef-Flash-Q8_0.gguf";
            ctx-size = 8192;
            batch-size = 8192;
            ubatch-size = 8192;
          };
        };
      };

      system.stateVersion = 6;
    };
}
