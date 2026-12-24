{ config, lib, ... }:
{
  homebrew.casks = [
    "handy"
    "rex-app"
    "signal"
  ];

  system.defaults = {
    dock.persistent-apps = lib.mkAfter [
      "/Applications/Rex.app"
      "/Applications/Signal.app"
      "/Users/${config.profile.username}/Applications/Slack.app"
    ];

    CustomUserPreferences."com.superlogical.rex" = {
      "Workspace.darkThemeID" = "sonoran-dusk";
      "Workspace.interfaceStyle" = "blendTheme";
      "Workspace.paneDensity" = "compact";
      "Workspace.sidebarPosition" = "right";
      "Workspace.sidebarShowsActivity" = false;
      "Workspace.tabStyle" = "vertical";
      "Workspace.terminalFontName" = "Hack Nerd Font Mono";
      "Workspace.terminalFontPointSize" = 14.0;
    };
  };

  home-manager.users.${config.profile.username} = {
    wallpaper.primary = "forage";
  };
}
