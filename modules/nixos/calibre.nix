{
  flake.modules.nixos.calibre =
    { config, pkgs, ... }:
    let
      inherit (config) media;
      cfg = config.services.calibre-web;
      library = cfg.options.calibreLibrary;
    in
    {
      media.directories.${library} = { };

      systemd.services.calibre-init = {
        requiredBy = [ "calibre-web.service" ];
        before = [ "calibre-web.service" ];
        environment.QT_QPA_PLATFORM = "offscreen";
        serviceConfig = {
          Type = "oneshot";
          RemainAfterExit = true;
          User = media.user;
          Group = media.group;
          UMask = "0002";
        };
        script = ''
          test -f ${library}/metadata.db \
            || ${cfg.calibrePackage}/bin/calibredb --with-library=${library} list >/dev/null
        '';
      };

      services.calibre-web = {
        enable = true;
        listen.ip = "127.0.0.1";
        listen.port = 8084;
        inherit (media) user group;
        calibrePackage = pkgs.calibre.override { speechSupport = false; };
        options = {
          calibreLibrary = "${media.libraryDir}/books";
          enableBookConversion = true;
          enableBookUploading = true;
        };
      };

      systemd.services.calibre-web.serviceConfig.UMask = "0002";

      proxy.services.calibre.port = cfg.listen.port;
    };
}
