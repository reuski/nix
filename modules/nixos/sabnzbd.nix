{
  flake.modules.nixos.sabnzbd =
    { config, ... }:
    let
      inherit (config) media;
      downloadDir = "${media.libraryDir}/usenet";
      port = 8081;
    in
    {
      services.sabnzbd = {
        enable = true;
        inherit (media) user group;
        allowConfigWrite = true;
        secretValues."@sabnzbd_api_key@" = config.sops.secrets."sabnzbd/api-key".path;
        settings.misc = {
          host = "127.0.0.1";
          inherit port;
          api_key = "@sabnzbd_api_key@";
          download_dir = "${downloadDir}/incomplete";
          complete_dir = "${downloadDir}/complete";
          permissions = "775";
          inet_exposure = "none";
          host_whitelist = config.proxy.services.sabnzbd.domain;
        };
      };

      proxy.services.sabnzbd.port = port;

      media.directories = {
        ${downloadDir} = { };
        "${downloadDir}/incomplete" = { };
        "${downloadDir}/complete" = { };
      };
    };
}
