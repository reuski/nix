{
  flake.modules.nixos.mumble = { pkgs, ... }: {
    services.murmur = {
      enable = true;
      package = pkgs.murmur.override { iceSupport = false; };
      openFirewall = true;
      password = "$MUMBLE_PASSWORD";
    };
  };
}
