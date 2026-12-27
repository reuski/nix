{ config, lib, ... }:
let
  tailnetServePorts = lib.unique (
    [
      80
      443
    ]
    ++ lib.mapAttrsToList (_: service: service.https) config.tailnet.services
  );
in
{
  networking.firewall.interfaces.tailscale0.allowedTCPPorts = tailnetServePorts;

  services.tailscale = {
    useRoutingFeatures = "server";
    extraSetFlags = [
      "--advertise-connector"
      "--advertise-exit-node"
    ];
  };

  programs.ssh = {
    knownHosts."shodan.reuski.dev".publicKey =
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIEjc8XN0aYtSBvBiHEUKZXwkxEYppZ0Ab0TL4q1L5uz8";
    hosts.deploy-shodan = {
      order = 100;
      HostName = "shodan.reuski.dev";
      BatchMode = true;
      StrictHostKeyChecking = true;
      UserKnownHostsFile = "none";
      IdentitiesOnly = true;
      IdentityFile = config.sops.secrets.deploy-ssh-key.path;
    };
  };

  systemd.network.networks."10-wan" = {
    networkConfig.DHCP = "no";
    address = [ "192.168.1.11/24" ];
    gateway = [ "192.168.1.1" ];
  };
}
