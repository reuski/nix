{
  flake.modules.nixos.navidrome = { config, ... }: {
    services.navidrome = {
      enable = true;
      settings = {
        Address = "127.0.0.1";
        MusicFolder = "${config.media.libraryDir}/music";
        Plugins.Enabled = false;
      };
    };

    users.users.navidrome.extraGroups = [ config.media.group ];
    media.directories.${config.services.navidrome.settings.MusicFolder} = { };
    proxy.services.navidrome.port = config.services.navidrome.settings.Port;
  };
}
