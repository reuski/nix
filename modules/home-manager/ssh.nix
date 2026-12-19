{ ... }:
{
  flake.modules.homeManager.ssh =
    {
      config,
      osConfig,
      pkgs,
      ...
    }:
    let
      secrets = (if pkgs.stdenv.hostPlatform.isDarwin then config else osConfig).sops.secrets;
    in
    {
      home.packages = [ pkgs.openssh ];

      programs.ssh = {
        enable = true;
        enableDefaultConfig = false;
        settings."*" = {
          IdentityFile = secrets."ssh/id_ed25519".path;
          IdentitiesOnly = true;
          AddKeysToAgent = "yes";
        };
      };

      home.file.".ssh/id_ed25519.pub".text = "${config.profile.sshPublicKey}\n";
    };
}
