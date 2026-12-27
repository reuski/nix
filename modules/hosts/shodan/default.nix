{ config, ... }:
let
  inherit (config.flake.modules) nixos;
in
{
  configurations.nixos.shodan = {
    imports = [
      ./_disko.nix
      ./_hardware.nix
      ./_ssh.nix
      nixos.server
      nixos.web
      nixos.tailnet
      ./_services.nix
    ];

    networking.domain = "reuski.dev";
    networking.firewall.trustedInterfaces = [ "tailscale0" ];

    services.resolved.settings.Resolve = {
      DNSSEC = "allow-downgrade";
      DNSOverTLS = "opportunistic";
      FallbackDNS = [
        "1.1.1.1#cloudflare-dns.com"
        "9.9.9.9#dns.quad9.net"
      ];
    };

    system.autoUpgrade.enable = false;

    nix.gc = {
      dates = "01:00";
      options = "--delete-older-than 3d";
    };
    nix.settings = {
      min-free = 1 * 1024 * 1024 * 1024;
      max-free = 2 * 1024 * 1024 * 1024;
    };

    services.tailscale = {
      useRoutingFeatures = "client";
      extraSetFlags = [ "--accept-routes=true" ];
    };

    systemd.network.networks."10-wan".networkConfig = {
      DHCP = "ipv4";
      IPv6PrivacyExtensions = false;
    };

    system.stateVersion = "26.11";
  };
}
