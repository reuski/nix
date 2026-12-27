{ config, ... }:
{
  home-manager.users.${config.profile.username}.wallpapers = [
    "range"
    "forage"
    "mountain"
  ];
}
