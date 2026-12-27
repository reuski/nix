{ config, ... }:
let
  localAddress = "192.168.1.11";
  publicDomains = [
    config.proxy.services.actual.domain
    "valheim.reuski.dev"
    "mumble.reuski.dev"
  ];
  tailnetDomain = "tail2fc4c2.ts.net";
in
{
  services.tailscale.extraSetFlags = [ "--accept-dns=false" ];

  networking.firewall = {
    allowedTCPPorts = [ 53 ];
    allowedUDPPorts = [ 53 ];
  };

  services.resolved.enable = false;
  networking.resolvconf.enable = false;
  environment.etc."resolv.conf".text = ''
    search ${tailnetDomain}
    nameserver 127.0.0.1
    options edns0
  '';

  services.adguardhome = {
    enable = true;
    settings = {
      http.address = "127.0.0.1:3000";
      dns = {
        bind_hosts = [
          "127.0.0.1"
          localAddress
        ];
        port = 53;
        upstream_dns = [
          "[/${tailnetDomain}/]100.100.100.100"
          "https://dns.quad9.net/dns-query"
        ];
        upstream_mode = "load_balance";
        bootstrap_dns = [
          "9.9.9.9"
          "149.112.112.112"
        ];
        fallback_dns = [ ];
        enable_dnssec = true;
        edns_client_subnet.enabled = false;
        anonymize_client_ip = true;
        allowed_clients = [
          "127.0.0.1"
          "192.168.1.0/24"
        ];
        ratelimit = 0;
        cache_enabled = true;
        cache_size = 67108864;
        cache_optimistic = true;
      };
      filtering = {
        protection_enabled = true;
        filtering_enabled = true;
        parental_enabled = false;
        safe_search.enabled = false;
        rewrites = [
          {
            domain = config.proxy.domain;
            answer = localAddress;
            enabled = true;
          }
          {
            domain = "*.${config.proxy.domain}";
            answer = localAddress;
            enabled = true;
          }
          {
            domain = "router.${config.proxy.domain}";
            answer = "192.168.1.1";
            enabled = true;
          }
          {
            domain = "wifi.${config.proxy.domain}";
            answer = "192.168.1.2";
            enabled = true;
          }
        ]
        ++ map (domain: {
          inherit domain;
          answer = localAddress;
          enabled = true;
        }) publicDomains;
      };
      filters = [
        {
          enabled = true;
          id = 1792287243;
          url = "https://raw.githubusercontent.com/hagezi/dns-blocklists/main/adblock/pro.txt";
        }
        {
          enabled = true;
          id = 1792287244;
          url = "https://raw.githubusercontent.com/hagezi/dns-blocklists/main/adblock/tif.txt";
        }
      ];
      querylog = {
        enabled = true;
        file_enabled = false;
        size_memory = 1000;
      };
      statistics = {
        enabled = true;
        interval = "24h";
      };
    };
  };

  services.avahi = {
    enable = true;
    nssmdns4 = true;
    settings.publish = {
      disable-publishing = false;
      publish-addresses = true;
      publish-workstation = true;
    };
  };

  services.cloudflare-dyndns = {
    enable = true;
    apiTokenFile = config.sops.secrets."cloudflare/dns-token".path;
    domains = publicDomains;
  };

  systemd.services.adguardhome = {
    wants = [ "network-online.target" ];
    after = [ "network-online.target" ];
    serviceConfig.StateDirectoryMode = "0700";
  };

  systemd.services.deploy = {
    after = [ "adguardhome.service" ];
    requires = [ "adguardhome.service" ];
  };
}
