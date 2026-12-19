{ config, inputs, ... }:
let
  inherit (config.flake.modules) homeManager;
in
{
  flake.modules.darwin.secrets =
    { config, ... }:
    {
      home-manager.users.${config.profile.username} = { config, ... }: {
        imports = [
          inputs.sops-nix.homeManagerModules.sops
          homeManager.secrets
          homeManager.ssh
        ];

        home.sessionVariables.SOPS_AGE_KEY_FILE = config.sops.secrets.admin_age_key.path;

        sops.age.keyFile = "${config.home.homeDirectory}/Library/Application Support/sops/age/keys.txt";
        sops.secrets.env.sopsFile = ../../secrets/env.yaml;
        sops.secrets."ssh/id_ed25519".sopsFile = ../../secrets/ssh.yaml;
        sops.secrets.admin_age_key.sopsFile = ../../secrets/admin.yaml;
      };
    };
}
