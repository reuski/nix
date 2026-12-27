{ config, inputs, ... }:
let
  inherit (config.flake.modules) generic homeManager nixos;
in
{
  flake.modules.generic.home = { config, ... }: {
    home-manager = {
      useGlobalPkgs = true;
      useUserPackages = true;
      backupFileExtension = "backup";
      users.${config.profile.username}.imports = [ homeManager.workstation ];
    };
  };

  flake.modules.homeManager.workstation = {
    imports = [
      homeManager.fish
      homeManager.vim
      homeManager.fzf
      homeManager.git
      homeManager.cli
      homeManager.secrets
      homeManager.ssh
      homeManager.wallpaper
      homeManager.direnv
      homeManager.pi
      homeManager.zed
    ];

    home.stateVersion = "26.11";
    fonts.fontconfig.enable = false;
    manual.manpages.enable = false;
    programs.man.generateCaches = false;
    programs.home-manager.enable = true;
  };

  flake.modules.nixos.workstation =
    { config, pkgs, ... }:
    let
      userSecret = sopsFile: {
        inherit sopsFile;
        owner = config.profile.username;
      };
    in
    {
      imports = [
        inputs.home-manager.nixosModules.home-manager
        generic.home
        nixos.base
        nixos.boot
        nixos.networkmanager
        nixos.users
        nixos.audio
        nixos.fonts
      ];

      sops.secrets = {
        env = userSecret ../../secrets/env.yaml;
        "ssh/id_ed25519" = userSecret ../../secrets/ssh.yaml;
        admin_age_key = userSecret ../../secrets/admin.yaml;
      };

      boot.kernelPackages = pkgs.linuxPackages_latest;
      hardware.graphics.enable = true;
      programs.localsend = {
        enable = true;
        openFirewall = true;
      };

      home-manager.users.${config.profile.username}.imports = [
        homeManager.packages
        homeManager.xdg
        homeManager.ghostty
        homeManager.zellij
      ];
    };
}
