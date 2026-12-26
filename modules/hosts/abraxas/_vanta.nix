{ ... }:
{
  launchd.daemons.vanta.serviceConfig = {
    Label = "com.vanta.metalauncher";
    ProgramArguments = [ "/usr/local/vanta/metalauncher" ];
    RunAtLoad = true;
    KeepAlive = true;
    StandardErrorPath = "/var/log/vanta_stderr.log";
  };

  launchd.user.agents.vanta-monitor.serviceConfig = {
    LimitLoadToSessionType = "Aqua";
    ProgramArguments = [
      "/usr/bin/open"
      "-g"
      "/usr/local/vanta/Vanta Device Monitor.app"
    ];
    RunAtLoad = true;
  };
}
