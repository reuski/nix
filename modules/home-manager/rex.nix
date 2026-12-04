{ ... }:
{
  flake.modules.homeManager.rex =
    { lib, ... }:
    {
      programs.fish.interactiveShellInit = lib.mkAfter ''
        if test -n "$REX_BIN_DIR"
          fish_add_path --path --prepend --move "$REX_BIN_DIR"
        end
      '';

      xdg.configFile."rex/init.lua".text = ''
        rex.bind("ctrl+cmd+g", "client.mode.enter", { name = "locked" })
        rex.bind("locked/ctrl+cmd+g", "client.mode.exit")
        rex.bind("locked/alt+t", "client.tab.new")
        rex.bind("locked/alt+w", "pane.close")
        rex.bind("locked/alt+n", "pane.split", { direction = "auto" })
        rex.bind("locked/alt+h", "pane.focus", { direction = "left" })
        rex.bind("locked/alt+left", "pane.focus", { direction = "left" })
        rex.bind("locked/alt+l", "pane.focus", { direction = "right" })
        rex.bind("locked/alt+right", "pane.focus", { direction = "right" })
        rex.bind("locked/alt+j", "pane.focus", { direction = "down" })
        rex.bind("locked/alt+down", "pane.focus", { direction = "down" })
        rex.bind("locked/alt+k", "pane.focus", { direction = "up" })
        rex.bind("locked/alt+up", "pane.focus", { direction = "up" })
        rex.mode("locked", { exclusive = true })
      '';
    };
}
