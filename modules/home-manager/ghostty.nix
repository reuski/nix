{ ... }:
{
  flake.modules.homeManager.ghostty = {
    programs.ghostty = {
      enable = true;

      settings = {
        font-family = "Hack Nerd Font";
        font-size = 14;
        theme = "Gruvbox Dark";
        background-opacity = 0.95;
        window-width = 140;
        window-height = 38;
        window-padding-x = 6;
        window-padding-y = 6;
        cursor-style = "bar";
        copy-on-select = true;
        auto-update = "off";
        keybind = [
          "super+t=ignore"
          "super+n=ignore"
          "alt+left=unbind"
          "alt+right=unbind"
        ];
        confirm-close-surface = false;
        gtk-single-instance = true;
        shell-integration = "fish";
        clipboard-read = "allow";
        clipboard-write = "allow";
        shell-integration-features = "ssh-terminfo,ssh-env,sudo";
      };
    };
  };
}
