{ config, lib, ... }:
{
  tailnet.services =
    lib.mapAttrs
      (
        name: settings:
        {
          inherit (config.proxy.services.${name}) host port;
        }
        // settings
      )
      {
        attic = { };
        audiobookshelf = { };
        degoog = { };
        hass = { };
        jellyfin = { };
        linkding = { };
        navidrome = { };
        ntfy.https = 2587;
        trek.https = 8443;
        vaultwarden = { };
      };

  proxy = {
    domain = "home.reuski.dev";
    services = {
      actual = {
        domain = "actual.reuski.dev";
        port = config.services.actual.settings.port;
        public = true;
      };
      skaldi.tailnet = false;
      degoog.accessLog = false;
      jellyfin.frameOptions = null;
      linkding.port = config.services.linkding.port;
      ntfy.port = 2586;
      heimdash.domain = config.proxy.domain;
    };
  };

  security.acme.certs.${config.proxy.domain} = {
    dnsProvider = "cloudflare";
    dnsResolver = "1.1.1.1:53";
    environmentFile = config.sops.templates."acme-cloudflare-env".path;
  };

  services.caddy.globalConfig = "grace_period 1m";
}
