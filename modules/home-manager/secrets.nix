{ inputs, ... }:
{
  flake.modules.homeManager.macSecrets = { config, ... }: {
    imports = [ inputs.sops-nix.homeManagerModules.sops ];

    sops.age.keyFile = "${config.home.homeDirectory}/Library/Application Support/sops/age/keys.txt";
    sops.secrets.env.sopsFile = ../../secrets/env.yaml;
    sops.secrets."ssh/id_ed25519".sopsFile = ../../secrets/ssh.yaml;
    sops.secrets.admin_age_key.sopsFile = ../../secrets/admin.yaml;
  };

  flake.modules.homeManager.secrets =
    {
      config,
      lib,
      osConfig,
      pkgs,
      ...
    }:
    let
      secrets = (if pkgs.stdenv.hostPlatform.isDarwin then config else osConfig).sops.secrets;
    in
    {
      home.packages = with pkgs; [
        age
        sops
        ssh-to-age
      ];

      home.sessionVariables.SOPS_AGE_KEY_FILE = secrets.admin_age_key.path;
      programs.ssh.settings."*".IdentityFile = secrets."ssh/id_ed25519".path;

      programs.fish.interactiveShellInit = ''
        set -l sops_env ${lib.escapeShellArg secrets.env.path}
        if test -r "$sops_env"
          for line in (string match -rv '^\s*(#|$)' < "$sops_env")
            set -l parts (string split -m 1 = -- $line)
            if test (count $parts) -eq 2; and string match -qr '^[A-Za-z_][A-Za-z0-9_]*$' "$parts[1]"
              set -gx $parts[1] $parts[2]
            end
          end
        end
      '';
    };
}
