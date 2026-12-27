{
  flake.modules.nixos.nix =
    { config, lib, ... }:
    {
      nix.gc.dates = lib.mkDefault "weekly";
      nix.settings = {
        nix-path = [ ];
        builders-use-substitutes = true;
        connect-timeout = 5;
        trusted-users = [ "@wheel" ];
        substituters = lib.optional (
          !config.services.atticd.enable
        ) "https://ukko.tail2fc4c2.ts.net:8090/ukko";
        trusted-public-keys = lib.optional (
          !config.services.atticd.enable
        ) "ukko:NjZT4Lc1JJvioCv4z6Qv8zDmX+v25+e2r/9qGjTzHkU=";
        auto-optimise-store = true;
      };

      system.autoUpgrade = {
        enable = lib.mkDefault true;
        upgrade = false;
        flake = "github:reuski/nix/main#${config.networking.hostName}";
        flags = [ "--no-update-lock-file" ];
        dates = lib.mkDefault "03:00";
        randomizedDelaySec = "45min";
        persistent = true;
      };
    };
}
