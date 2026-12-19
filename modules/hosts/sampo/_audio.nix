{
  config,
  pkgs,
  ...
}:
{
  services.pipewire = {
    wireplumber.extraConfig."50-bluez-disabled"."wireplumber.profiles".main."hardware.bluetooth" =
      "disabled";
    wireplumber.extraConfig."50-audio-routing" = {
      "device.profile.priority.rules" = [
        {
          matches = [ { "device.name" = "alsa_card.pci-0000_01_00.1"; } ];
          actions.update-props.priorities = [
            "output:hdmi-stereo-extra1"
            "off"
          ];
        }
      ];
      "monitor.alsa.rules" = [
        {
          matches = [ { "node.nick" = "LG TV"; } ];
          actions.update-props."priority.session" = 1600;
        }
        {
          matches = [
            { "node.nick" = "Q27G3XMN"; }
            { "node.nick" = "LG ULTRAGEAR+"; }
          ];
          actions.update-props."node.disabled" = true;
        }
        {
          matches = [
            { "node.name" = "~alsa_output\.usb-Yamaha_Corporation_Steinberg_UR22C.*"; }
          ];
          actions.update-props = {
            "priority.session" = 1500;
            "session.suspend-timeout-seconds" = 0;
          };
        }
        {
          matches = [
            { "node.name" = "~alsa_input\.usb-Yamaha_Corporation_Steinberg_UR22C.*"; }
          ];
          actions.update-props = {
            "priority.session" = 1500;
            "session.suspend-timeout-seconds" = 0;
          };
        }
        {
          matches = [
            { "node.name" = "~alsa_input.*[Yy]eti.*"; }
          ];
          actions.update-props."priority.session" = 2000;
        }
      ];
    };
    extraConfig.pipewire."92-low-latency" = {
      "context.properties" = {
        "default.clock.rate" = 48000;
        "default.clock.quantum" = 64;
        "default.clock.min-quantum" = 32;
        "default.clock.max-quantum" = 2048;
      };
    };
  };

  users.users.${config.profile.username}.extraGroups = [
    "audio"
    "render"
    "input"
  ];

  security.pam.loginLimits = [
    {
      domain = "@audio";
      item = "rtprio";
      type = "-";
      value = 99;
    }
    {
      domain = "@audio";
      item = "memlock";
      type = "-";
      value = "unlimited";
    }
    {
      domain = "@audio";
      item = "nofile";
      type = "-";
      value = 99999;
    }
  ];

  home-manager.users.${config.profile.username}.home.packages = with pkgs; [
    mumble
    (reaper.override { jackLibrary = config.services.pipewire.package.jack; })
    config.services.pipewire.package.jack
    (reaper-sws-extension.overrideAttrs (old: {
      cmakeFlags = (old.cmakeFlags or [ ]) ++ [ "-DCMAKE_CXX_STANDARD=17" ];
    }))
    (reaper-reapack-extension.overrideAttrs (old: {
      cmakeFlags = old.cmakeFlags ++ [ "-DCMAKE_CXX_STANDARD=17" ];
    }))
    yabridge
    yabridgectl
    qpwgraph
    wineWow64Packages.staging
  ];
}
