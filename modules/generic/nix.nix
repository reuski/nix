{
  flake.modules.generic.nix = { lib, pkgs, ... }: {
    nix = {
      package = pkgs.nixVersions.latest;
      channel.enable = false;
      settings = {
        experimental-features = [
          "nix-command"
          "flakes"
        ];
        substituters = [ "https://reuski.cachix.org" ];
        trusted-public-keys = [
          "reuski.cachix.org-1:eIWz4qd8JPuIm9XZxbfSQ802IhhJv2EarUiIG0IXSTs="
        ];
      };
      gc = {
        automatic = true;
        options = lib.mkDefault "--delete-older-than 7d";
      };
    };
  };
}
