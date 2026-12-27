{
  flake.modules.nixos.users =
    { config, pkgs, ... }:
    let
      inherit (config.profile) username;
    in
    {
      programs.fish.enable = true;

      sops.secrets."users/${username}/password" = {
        neededForUsers = true;
        sopsFile = ../../secrets/users.yaml;
      };

      users.users.${username} = {
        hashedPasswordFile = config.sops.secrets."users/${username}/password".path;
        extraGroups = [
          "networkmanager"
          "video"
        ];
        shell = pkgs.fish;
      };
    };
}
