{ ... }:
{
  flake.modules.nixos.boot = {
    boot.loader.systemd-boot = {
      enable = true;
      bootCounting.enable = true;
      configurationLimit = 4;
      editor = false;
    };
    boot.loader.efi.canTouchEfiVariables = true;
  };
}
