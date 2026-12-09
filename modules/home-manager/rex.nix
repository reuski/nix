{ ... }:
{
  flake.modules.homeManager.rex =
    { config, ... }:
    {
      home.file.".gemini/config/skills.json".text = builtins.toJSON {
        entries = [ { path = "${config.home.homeDirectory}/.agents/skills/rex"; } ];
      };

      xdg.configFile."rex/init.lua".text = ''
        rex.bind("alt+cmd+.", "pane.view_activity")
      '';
    };
}
