{ config, ... }:
let
  inherit (config.flake.modules) darwin homeManager;
in
{
  configurations.darwin.abraxas =
    { config, pkgs, ... }:
    {
      imports = [
        darwin.mac
        ./_colima.nix
        ./_desktop.nix
        ./_vanta.nix
      ];

      networking.computerName = config.networking.hostName;
      networking.localHostName = config.networking.hostName;

      nixpkgs.hostPlatform = "aarch64-darwin";

      profile.email = "sami@valohai.com";

      home-manager.users.${config.profile.username} = {
        imports = [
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
            hf-repo = "unsloth/Muse-Glimmer-1.5-30B-GGUF:UD-Q6_K_XL";
            cache-type-k = "f16";
            cache-type-v = "f16";
            ctx-checkpoints = 8;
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
