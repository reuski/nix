{
  flake.modules.homeManager.secrets =
    { pkgs, ... }:
    {
      home.packages = with pkgs; [
        age
        sops
        ssh-to-age
      ];

      home.file.".config/sops/age/.keep".text = "";
    };
}
