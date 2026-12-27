{ config, ... }:
{
  flake.modules.nixos.fonts = { pkgs, ... }: {
    imports = [ config.flake.modules.generic.fonts ];

    fonts.enableDefaultPackages = false;
    fonts.packages = with pkgs; [
      noto-fonts
      noto-fonts-cjk-sans
      noto-fonts-color-emoji
    ];
    fonts.fontconfig.defaultFonts = {
      sansSerif = [
        "Inter"
        "Noto Sans"
        "Noto Sans CJK JP"
      ];
      serif = [ "Noto Serif" ];
      monospace = [
        "Hack Nerd Font"
        "Noto Sans Mono"
      ];
      emoji = [ "Noto Color Emoji" ];
    };
  };
}
