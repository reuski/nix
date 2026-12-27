{
  flake.modules.homeManager.wallpaper =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    {
      options.wallpapers = lib.mkOption {
        type = lib.types.nonEmptyListOf lib.types.str;
        apply = map (name: "${./wallpapers/${name}.png}");
        description = "Wallpaper names in display order, primary first.";
      };

      config.home.activation.wallpaper = lib.mkIf pkgs.stdenv.hostPlatform.isDarwin (
        lib.hm.dag.entryAfter [ "writeBoundary" ] ''
          /usr/bin/osascript -e 'tell app "Finder" to set desktop picture to POSIX file "${builtins.head config.wallpapers}"' &>/dev/null || true
        ''
      );
    };
}
