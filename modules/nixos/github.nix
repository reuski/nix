{
  flake.modules.nixos.github =
    {
      config,
      lib,
      ...
    }:
    let
      repos = [
        "juttu"
        "hevi.live"
      ];
    in
    {
      sops.secrets = lib.genAttrs (map (repo: "ssh/github-${repo}") repos) (_: { });
      programs.git = {
        enable = true;
        config.url = lib.genAttrs' repos (
          repo:
          lib.nameValuePair "ssh://git@github-${repo}/reuski/${repo}" {
            insteadOf = "ssh://git@github.com/reuski/${repo}";
          }
        );
      };

      programs.ssh = {
        knownHosts.github = {
          hostNames = [ "github.com" ];
          publicKey = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIOMqqnkVzrm0SdG6UOoqKLsabgH5C9okWi0dh2l9GKJl";
        };
        hosts = builtins.listToAttrs (
          lib.imap1 (
            order: repo:
            lib.nameValuePair "github-${repo}" {
              inherit order;
              HostName = "github.com";
              BatchMode = true;
              StrictHostKeyChecking = true;
              IdentitiesOnly = true;
              IdentityFile = config.sops.secrets."ssh/github-${repo}".path;
            }
          ) repos
        );
      };
    };
}
