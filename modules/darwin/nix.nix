{
  flake.modules.darwin.nix =
    { config, ... }:
    {
      nix.settings.trusted-users = [ "@admin" ];
      nix.gc.interval = [
        {
          Weekday = 7;
          Hour = 3;
          Minute = 15;
        }
      ];
      nix.optimise = {
        automatic = true;
        interval = [
          {
            Weekday = 7;
            Hour = 4;
            Minute = 15;
          }
        ];
      };

      launchd.daemons.nix-darwin-upgrade.serviceConfig = {
        ProgramArguments = [
          "${config.system.profile}/sw/bin/darwin-rebuild"
          "switch"
          "--flake"
          "github:reuski/nix/main#${config.networking.hostName}"
          "--refresh"
          "--no-update-lock-file"
        ];
        EnvironmentVariables.HOME = "/var/root";
        AbandonProcessGroup = true;
        StartCalendarInterval = {
          Hour = 4;
          Minute = 30;
        };
        StandardOutPath = "/var/log/nix-darwin-upgrade.log";
        StandardErrorPath = "/var/log/nix-darwin-upgrade.err.log";
        Nice = 19;
        LowPriorityIO = true;
        ProcessType = "Background";
      };
    };
}
