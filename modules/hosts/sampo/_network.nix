{ lib, ... }:
{
  networking.networkmanager.unmanaged = [ "type:wifi" ];
  networking.wireless.enable = lib.mkForce false;
}
