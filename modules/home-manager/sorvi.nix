{ ... }:
{
  flake.modules.homeManager.sorvi =
    { config, pkgs, ... }:
    let
      sorvi = pkgs.writeShellApplication {
        name = "sorvi";
        text = ''
          prefix="$HOME/.local/share/sorvi"
          if [ ! -x "$prefix/bin/sorvi" ]; then
            echo "sorvi: $prefix/bin/sorvi is missing or not executable" >&2
            echo "From ~/projects/sorvi, run: devenv test && devenv shell -- zig build --prefix \"$prefix\"" >&2
            exit 1
          fi
          exec "$prefix/bin/sorvi" "$@"
        '';
      };
    in
    {
      home.packages = [ sorvi ];
      xdg.configFile."sorvi/AGENTS.md".source = ./pi/rules.md;
      xdg.configFile."sorvi/settings.json".text = builtins.toJSON {
        model = "deepseek/deepseek-flash";
        llamaPort = config.llama.port;
        searchUrl = "https://ukko.tail2fc4c2.ts.net:4444/api/search";
      };
    };
}
