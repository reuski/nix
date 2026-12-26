{ inputs, ... }:
{
  flake.modules.darwin.homebrew =
    { config, pkgs, ... }:
    let
      brew = "${config.homebrew.prefix}/bin/brew";
      home = config.users.users.${config.homebrew.user}.home;
    in
    {
      imports = [ inputs.nix-homebrew.darwinModules.nix-homebrew ];

      nix-homebrew = {
        enable = true;
        user = config.profile.username;
      };

      homebrew = {
        enable = true;
        greedyCasks = true;
        global.autoUpdate = false;
        onActivation.cleanup = "uninstall";
      };

      launchd.daemons.homebrew-upgrade = {
        environment = {
          HOME = home;
          HOMEBREW_NO_AUTO_UPDATE = "1";
          HOMEBREW_CURLRC = toString (pkgs.writeText "brew-upgrade.curlrc" "retry-all-errors\n");
        };
        script = "${brew} update && exec ${brew} upgrade --greedy";
        serviceConfig = {
          UserName = config.homebrew.user;
          StartCalendarInterval = {
            Hour = 5;
            Minute = 0;
          };
          StandardOutPath = "${home}/Library/Logs/homebrew-upgrade.log";
          StandardErrorPath = "${home}/Library/Logs/homebrew-upgrade.err.log";
          Nice = 19;
          LowPriorityIO = true;
          ProcessType = "Background";
        };
      };
    };
}
