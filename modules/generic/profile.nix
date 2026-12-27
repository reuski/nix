{
  flake.modules.generic.profile = { lib, ... }: {
    options.profile = {
      username = lib.mkOption {
        type = lib.types.str;
        default = "reuski";
      };
      fullName = lib.mkOption {
        type = lib.types.str;
        default = "Sami Reunanen";
      };
      email = lib.mkOption {
        type = lib.types.str;
        default = "sami@reuski.dev";
      };
      sshPublicKey = lib.mkOption {
        type = lib.types.str;
        default = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIOYOhwRvjVJHFoTPD02CCbvnvBUeS1eq1jSmUvfYCmbp sami@reuski.dev";
      };
    };

    config.time.timeZone = "Europe/Helsinki";
  };
}
