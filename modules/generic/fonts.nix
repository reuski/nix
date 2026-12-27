{
  flake.modules.generic.fonts = { pkgs, ... }: {
    fonts.packages = with pkgs; [
      nerd-fonts.hack
      inter
    ];
  };
}
