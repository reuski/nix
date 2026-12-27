{
  flake.modules.homeManager.direnv = { pkgs, ... }: {
    home.packages = [ pkgs.devenv ];
    programs.direnv = {
      enable = true;
      nix-direnv.enable = true;
      config.global.hide_env_diff = true;
    };
  };
}
