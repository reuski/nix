{
  flake.modules.homeManager.vim =
    { pkgs, ... }:
    {
      programs.vim = {
        enable = true;
        defaultEditor = true;
        packageConfigurable = pkgs.vim-full.override { guiSupport = "no"; };
        plugins = [ pkgs.vimPlugins.gruvbox ];
        extraConfig = builtins.readFile ../generic/vimrc;
      };
    };
}
