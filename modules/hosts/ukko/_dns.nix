{
  config,
  lib,
  pkgs,
  ...
}:
let
  hagezi = "https://hagezi-mirror.dnsbunker.org/adblock";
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
        filters_update_interval = 8;
        blocked_services.ids = [ ];
        parental_enabled = false;
        safebrowsing_enabled = false;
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
          name = "HaGeZi Pro";
          url = "${hagezi}/pro.txt";
        }
        {
          enabled = true;
          id = 1792287244;
          name = "HaGeZi Threat Intelligence Feeds";
          url = "${hagezi}/tif.txt";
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

  systemd.services.adguard-filter-check = {
    description = "Notify ntfy if AdGuard Home blocklists stop updating";
    startAt = "daily";
    serviceConfig = {
      Type = "oneshot";
      DynamicUser = true;
      SupplementaryGroups = [ "systemd-journal" ];
    };
    path = [ pkgs.curl ];
    script = lib.concatMapStringsSep "\n" (filter: ''
      if ! journalctl -q -u adguardhome.service --since '48 hours ago' -n 1 \
        -g 'filter updated id=${toString filter.id} ' | grep -Eq 'rules_count=[1-9][0-9]{5,}'; then
        curl -fsS --max-time 10 --data-raw \
          ${lib.escapeShellArg "${config.networking.hostName} // No healthy ${filter.name} update in 48h"} "${config.alerts.ntfy}"
      fi
    '') (lib.filter (f: f.enabled) config.services.adguardhome.settings.filters);
  };

  systemd.services.deploy = {
    after = [ "adguardhome.service" ];
    requires = [ "adguardhome.service" ];
  };
}
