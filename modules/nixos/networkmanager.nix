{
  flake.modules.nixos.networkmanager = {
    networking.networkmanager = {
      enable = true;
      dns = "systemd-resolved";
    };

    networking.nftables.enable = true;

    services.resolved.enable = true;
  };
}
