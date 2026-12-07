{ ... }:
{
  flake.modules.homeManager.rex =
    { config, lib, ... }:
    {
      home.file.".gemini/config/skills.json".text = builtins.toJSON {
        entries = [ { path = "${config.home.homeDirectory}/.agents/skills/rex"; } ];
      };

      programs.fish.interactiveShellInit = lib.mkAfter ''
        if test -n "$REX_BIN_DIR"
          fish_add_path --path --prepend --move "$REX_BIN_DIR"
        end
      '';
    };
}
