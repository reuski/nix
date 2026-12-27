{
  config,
  lib,
  ...
}:
{
  services.skaldi.enable = true;
  services.skaldi.settings.opensubsonic = {
    enabled = true;
    library_id = "navidrome";
    base_url = "http://127.0.0.1:${toString config.services.navidrome.settings.Port}";
    username = "admin";
    token_file = "/run/credentials/skaldi.service/opensubsonic-token";
  };

  services.pulseaudio.enable = false;
  security.rtkit.enable = true;
  services.pipewire = {
    enable = true;
    systemWide = true;
    pulse.enable = true;
    raopOpenFirewall = true;
    wireplumber.extraConfig."50-bluez-disabled"."wireplumber.profiles".main."hardware.bluetooth" =
      "disabled";
    extraConfig.pipewire."10-raop-discover"."context.modules" = [
      {
        name = "libpipewire-module-raop-discover";
        args."stream.rules" = [
          {
            matches = [ { "raop.hostname" = "st5-959f56.local"; } ];
            actions.create-stream = { };
          }
        ];
      }
    ];
  };

  systemd.services.skaldi = {
    environment = {
      PIPEWIRE_RUNTIME_DIR = "/run/pipewire";
      PULSE_SERVER = "unix:/run/pulse/native";
    };
    serviceConfig.SupplementaryGroups = lib.mkForce [
      "pipewire"
    ];
    serviceConfig.LoadCredential = [
      "opensubsonic-token:${config.sops.secrets."navidrome/admin-password".path}"
    ];
  };
}
