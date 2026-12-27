{
  flake.modules.nixos.locale =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      regional = "fi_FI.UTF-8";
    in
    {
      i18n.defaultLocale = "en_US.UTF-8";
      i18n.extraLocaleSettings = {
        LC_TIME = regional;
        LC_MEASUREMENT = regional;
        LC_MONETARY = regional;
        LC_PAPER = regional;
        LC_NUMERIC = regional;
      };
      i18n.supportedLocales = [
        "${config.i18n.defaultLocale}/UTF-8"
        "${regional}/UTF-8"
      ];

      services.xserver.xkb = {
        model = lib.mkDefault "pc105";
        options = lib.mkDefault "";
        variant = lib.mkDefault "altgr-intl";
      };

      console = {
        keyMap = config.services.xserver.xkb.layout;
        font = "${pkgs.terminus_font}/share/consolefonts/ter-v24n.psf.gz";
      };
    };
}
