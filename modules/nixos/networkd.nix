{
  flake.modules.nixos.networkd = {
    boot.kernelModules = [ "tcp_bbr" ];
    boot.kernel.sysctl = {
      "net.core.default_qdisc" = "fq";
      "net.ipv4.tcp_congestion_control" = "bbr";
    };

    networking = {
      useDHCP = false;
      useNetworkd = true;
      nftables.enable = true;
      firewall = {
        checkReversePath = "loose";
        logRefusedConnections = false;
      };
    };

    systemd.network = {
      wait-online.anyInterface = true;
      networks."10-wan" = {
        matchConfig.Name = "en* eth*";
        networkConfig = {
          IPv6AcceptRA = true;
          LinkLocalAddressing = "ipv6";
        };
        dhcpV4Config.RouteMetric = 100;
        ipv6AcceptRAConfig.RouteMetric = 100;
        linkConfig.RequiredForOnline = "routable";
      };
    };
  };
}
