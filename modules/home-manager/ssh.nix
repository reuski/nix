{
  flake.modules.homeManager.ssh =
    {
      osConfig,
      pkgs,
      ...
    }:
    {
      home.packages = [ pkgs.openssh ];

      programs.ssh = {
        enable = true;
        enableDefaultConfig = false;
        settings."*" = {
          IdentitiesOnly = true;
          AddKeysToAgent = "yes";
        };
      };

      home.file.".ssh/id_ed25519.pub".text = "${osConfig.profile.sshPublicKey}\n";
    };
}
