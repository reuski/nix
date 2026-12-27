{
  flake.modules.nixos.proxy =
    {
      config,
      lib,
      ...
    }:
    let
      cfg = config.proxy;
      inherit (lib)
        concatStringsSep
        mapAttrsToList
        mkIf
        mkOption
        optionalString
        types
        unique
        ;

      public = lib.filterAttrs (_: service: service.public) cfg.services;
      internal = lib.filterAttrs (_: service: !service.public) cfg.services;

      headers = service: ''
        header {
          X-Content-Type-Options "nosniff"
          ${optionalString (service.frameOptions != null) "X-Frame-Options \"${service.frameOptions}\""}
          Referrer-Policy "strict-origin-when-cross-origin"
          X-Robots-Tag "noindex, nofollow"
        }
      '';

      route = name: service: ''
        @${name} {
          host ${service.domain}
          remote_ip 192.168.1.0/24${optionalString service.tailnet " 100.64.0.0/10"}
        }
        handle @${name} {
          ${optionalString (!service.accessLog) "log_skip"}
          ${headers service}
          reverse_proxy ${service.host}:${toString service.port}
        }
      '';

      routes = concatStringsSep "\n" (mapAttrsToList route internal);
      domains = mapAttrsToList (_name: service: service.domain) cfg.services;
      endpoints = mapAttrsToList (
        _name: service: "${service.host}:${toString service.port}"
      ) cfg.services;

      serviceType = types.submodule (
        { name, ... }:
        {
          options = {
            domain = mkOption {
              type = types.str;
              default = "${name}.${cfg.domain}";
            };
            host = mkOption {
              type = types.str;
              default = "127.0.0.1";
            };
            port = mkOption { type = types.port; };
            accessLog = mkOption {
              type = types.bool;
              default = true;
            };
            frameOptions = mkOption {
              type = types.nullOr types.str;
              default = "SAMEORIGIN";
              description = "X-Frame-Options value; null omits the header.";
            };
            public = mkOption {
              type = types.bool;
              default = false;
              description = "Allow requests from outside the local LAN and tailnet.";
            };
            tailnet = mkOption {
              type = types.bool;
              default = true;
              description = "Allow requests from the tailnet.";
            };
          };
        }
      );
    in
    {
      options.proxy = {
        domain = mkOption { type = types.str; };
        services = mkOption {
          type = types.attrsOf serviceType;
          default = { };
        };
      };

      config = mkIf (cfg.services != { }) {
        assertions = [
          {
            assertion = builtins.length domains == builtins.length (unique domains);
            message = "proxy service domains must be unique.";
          }
          {
            assertion = builtins.length endpoints == builtins.length (unique endpoints);
            message = "proxy service endpoints (host:port) must be unique.";
          }
        ];

        security.acme = {
          acceptTerms = true;
          defaults.email = config.profile.email;
          certs.${cfg.domain}.extraDomainNames = mapAttrsToList (_: service: service.domain) public ++ [
            "*.${cfg.domain}"
          ];
        };

        services.caddy = {
          enable = true;
          openFirewall = true;
          virtualHosts = {
            ${cfg.domain} = {
              serverAliases = [ "*.${cfg.domain}" ];
              useACMEHost = cfg.domain;
              extraConfig = ''
                ${routes}
                handle {
                  respond 404
                }
              '';
            };
          }
          // lib.mapAttrs' (
            _: service:
            lib.nameValuePair service.domain {
              useACMEHost = cfg.domain;
              extraConfig = "reverse_proxy ${service.host}:${toString service.port}";
            }
          ) public;
        };
      };
    };
}
