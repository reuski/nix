{
  flake.modules.homeManager.cli =
    { pkgs, ... }:
    {
      home.packages = [ pkgs.ncdu ];

      programs = {
        bat = {
          enable = true;
          config.theme = "gruvbox-dark";
        };
        eza = {
          enable = true;
          git = true;
          icons = "auto";
        };
        fd.enable = true;
        jq.enable = true;
        ripgrep.enable = true;
        zoxide.enable = true;
      };
    };
}
