{ ... }:
{
  flake.modules.darwin.nix =
    { config, pkgs, ... }:
    {
      nix.enable = true;
      nix.package = pkgs.nix;
      nix.channel.enable = false;
      nix.nixPath = [ ];

      nix.settings = {
        experimental-features = [
          "nix-command"
          "flakes"
        ];
        trusted-users = [ "@admin" ];
        extra-substituters = [ "https://reuski.cachix.org" ];
        extra-trusted-public-keys = [
          "reuski.cachix.org-1:eIWz4qd8JPuIm9XZxbfSQ802IhhJv2EarUiIG0IXSTs="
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
