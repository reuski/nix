{
  flake.modules.nixos.audiobookshelf = { config, ... }: {
    services.audiobookshelf = {
      enable = true;
      group = config.media.group;
    };

    proxy.services.audiobookshelf.port = config.services.audiobookshelf.port;
    media.directories."${config.media.libraryDir}/audiobooks" = { };
    systemd.services.audiobookshelf.serviceConfig.UMask = "0002";
  };
}
