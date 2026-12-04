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
    };
}
