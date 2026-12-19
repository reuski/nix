{ config, ... }:
let
  inherit (config.flake.modules) generic homeManager nixos;
in
{
  flake.modules.nixos.base = {
    imports = [
      generic.profile
      nixos.nixpkgs
      nixos.core
      nixos.secrets
      nixos.locale
      nixos.nix
      nixos.gc
      nixos.tailscale
    ];
  };

  flake.modules.homeManager.base =
    { config, ... }:
    {
      imports = [
        generic.profile
        homeManager.fish
        homeManager.bat
        homeManager.delta
        homeManager.vim
        homeManager.eza
        homeManager.fzf
        homeManager.git
        homeManager.cli
      ];

      home.username = config.profile.username;
      home.homeDirectory = config.profile.homeDirectory;
      home.stateVersion = "26.11";

      fonts.fontconfig.enable = false;

      manual.manpages.enable = false;
      programs.man.generateCaches = false;
      programs.home-manager.enable = true;
    };
}
