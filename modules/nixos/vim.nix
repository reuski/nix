{
  flake.modules.nixos.vim =
    { pkgs, ... }:
    let
      vim = (pkgs.vim-full.override { guiSupport = "no"; }).customize {
        name = "vim";
        vimrcConfig = {
          packages.gruvbox.start = [ pkgs.vimPlugins.gruvbox ];
          customRC = builtins.readFile ../generic/vimrc;
        };
      };
    in
    {
      environment.systemPackages = [ vim ];
      environment.variables = {
        EDITOR = "vim";
        VISUAL = "vim";
      };
    };
}
