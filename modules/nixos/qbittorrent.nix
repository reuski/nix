{
  flake.modules.nixos.qbittorrent =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      cfg = config.qbittorrent;
      inherit (config) media;
      quadlet = config.virtualisation.quadlet;
      inherit (lib)
        getExe
        getExe'
        mkOption
        types
        ;
      port = toString cfg.webuiPort;
      qbtSetPortUp = "/bin/sh -c 'wget -qO- --retry-connrefused --timeout=10 --post-data \"json={\\\"listen_port\\\":{{PORT}},\\\"current_network_interface\\\":\\\"{{VPN_INTERFACE}}\\\",\\\"random_port\\\":false,\\\"upnp\\\":false}\" http://127.0.0.1:${port}/api/v2/app/setPreferences'";
      qbtSetPortDown = "/bin/sh -c 'wget -qO- --retry-connrefused --timeout=10 --post-data \"json={\\\"listen_port\\\":0,\\\"current_network_interface\\\":\\\"lo\\\"}\" http://127.0.0.1:${port}/api/v2/app/setPreferences'";
      piaCa = pkgs.fetchurl {
        url = "https://raw.githubusercontent.com/pia-foss/manual-connections/master/ca.rsa.4096.crt";
        hash = "sha256-Mumx0UM+qXYU8qFMbjWOP1fAVwzJ9rLugSaZumlsZqs=";
      };
      gluetunPreStart = pkgs.writeShellApplication {
        name = "gluetun-prestart";
        runtimeInputs = with pkgs; [
          coreutils
          curl
          gnused
          iproute2
          jq
          podman
          util-linux
          wireguard-tools
        ];
        text = ''
          infra_pid=$(podman inspect vpn-infra --format '{{.State.Pid}}' 2>/dev/null || true)
          if [ -n "$infra_pid" ] && [ "$infra_pid" -gt 0 ] 2>/dev/null; then
            nsenter -t "$infra_pid" -n ip link del tun0 2>/dev/null || true
            for family in -4 -6; do
              for priority in 98 99 100 101; do
                while nsenter -t "$infra_pid" -n ip "$family" rule del priority "$priority" 2>/dev/null; do :; done
              done
              nsenter -t "$infra_pid" -n ip "$family" route flush table 51820 2>/dev/null || true
            done
          fi

          region=${lib.escapeShellArg cfg.region}
          runtime=/run/gluetun

          install -d -m 0700 "$runtime" "$runtime/wireguard"
          rm -f /var/lib/gluetun/piaportforward.json
          curl_flags=(--fail --silent --show-error --location --connect-timeout 10 --retry 15 --retry-delay 2 --retry-all-errors)

          token=$(curl "''${curl_flags[@]}" \
            --form "username=<${config.sops.secrets."pia/username".path}" \
            --form "password=<${config.sops.secrets."pia/password".path}" \
            https://www.privateinternetaccess.com/api/client/v2/token | jq -er .token)

          regions=$(curl "''${curl_flags[@]}" https://serverlist.piaservers.net/vpninfo/servers/v6 | sed -n '1p')
          region_data=$(printf '%s' "$regions" | jq -er --arg region "$region" '.regions[] | select(.id == $region) | select(.port_forward == true)')
          server_ip=$(printf '%s' "$region_data" | jq -er '.servers.wg[0].ip')
          server_host=$(printf '%s' "$region_data" | jq -er '.servers.wg[0].cn')
          server_hostname=$(printf '%s' "$region_data" | jq -er '.dns')

          private_key=$(wg genkey)
          public_key=$(printf '%s' "$private_key" | wg pubkey)
          wireguard_response=$(printf '%s' "$token" | curl "''${curl_flags[@]}" --get \
            --connect-to "$server_host::$server_ip:" \
            --cacert ${piaCa} \
            --data-urlencode "pt@-" \
            --data-urlencode "pubkey=$public_key" \
            "https://$server_host:1337/addKey")
          test "$(printf '%s' "$wireguard_response" | jq -er .status)" = OK

          config_tmp=$(mktemp "$runtime/wireguard/wg0.conf.XXXXXX")
          env_tmp=$(mktemp "$runtime/pia-wireguard.env.XXXXXX")

          cat >"$config_tmp" <<EOF
          [Interface]
          Address = $(printf '%s' "$wireguard_response" | jq -er .peer_ip)
          PrivateKey = $private_key

          [Peer]
          PersistentKeepalive = 25
          PublicKey = $(printf '%s' "$wireguard_response" | jq -er .server_key)
          AllowedIPs = 0.0.0.0/0
          Endpoint = $server_ip:$(printf '%s' "$wireguard_response" | jq -er .server_port)
          EOF

          printf 'SERVER_NAMES=%s\nSERVER_HOSTNAMES=%s\n' \
            "''${server_host%%.*}" "$server_hostname" >"$env_tmp"
          chmod 0400 "$config_tmp" "$env_tmp"
          mv "$config_tmp" "$runtime/wireguard/wg0.conf"
          mv "$env_tmp" "$runtime/pia-wireguard.env"
        '';
      };
      gluetunWatchdog = pkgs.writeShellApplication {
        name = "gluetun-watchdog";
        runtimeInputs = [
          pkgs.podman
          pkgs.systemd
        ];
        text = ''
          case "$(podman inspect gluetun --format '{{.State.Health.Status}}' 2>/dev/null)" in
            healthy|starting|"") ;;
            *) systemctl restart vpn-pod.service ;;
          esac
        '';
      };
    in
    {
      options.qbittorrent = {
        webuiPort = mkOption {
          type = types.port;
          default = 8080;
        };
        downloadDir = mkOption {
          type = types.str;
          default = "${media.libraryDir}/torrents";
          description = "Torrent download/seed dir; under libraryDir so it shares the media filesystem (hardlinks) and relocates with it.";
        };
        region = mkOption {
          type = types.str;
          default = "nl_amsterdam";
        };
      };

      config = {
        virtualisation.quadlet = {
          pods.vpn.podConfig = {
            exitPolicy = "continue";
            publishPorts = [ "127.0.0.1:${port}:${port}" ];
          };

          containers.gluetun = {
            containerConfig = {
              image = "ghcr.io/qdm12/gluetun:latest";
              pod = quadlet.pods.vpn.ref;
              addCapabilities = [ "NET_ADMIN" ];
              devices = [ "/dev/net/tun" ];
              startWithPod = true;
              healthCmd = "wget -q -O /dev/null --timeout=10 http://127.0.0.1:9999/";
              healthInterval = "1m";
              healthRetries = 5;
              healthTimeout = "15s";
              healthStartPeriod = "40s";
              environments = {
                VPN_SERVICE_PROVIDER = "custom";
                VPN_TYPE = "wireguard";
                VPN_PORT_FORWARDING = "on";
                VPN_PORT_FORWARDING_PROVIDER = "private internet access";
                VPN_PORT_FORWARDING_UP_COMMAND = qbtSetPortUp;
                VPN_PORT_FORWARDING_DOWN_COMMAND = qbtSetPortDown;
                FIREWALL_OUTBOUND_SUBNETS = "192.168.1.0/24";
              };
              environmentFiles = [
                config.sops.templates."pia-gluetun-env".path
                "/run/gluetun/pia-wireguard.env"
              ];
              volumes = [
                "/var/lib/gluetun:/gluetun"
                "/run/gluetun/wireguard:/gluetun/wireguard:ro"
              ];
            };
            unitConfig = {
              Upholds = [ "qbittorrent.service" ];
              After = [
                "adguardhome.service"
                "network-online.target"
              ];
              Wants = [
                "adguardhome.service"
                "network-online.target"
              ];
            };
          };

          containers.qbittorrent = {
            containerConfig = {
              image = "lscr.io/linuxserver/qbittorrent:latest";
              pod = quadlet.pods.vpn.ref;
              startWithPod = true;
              environments = media.containerEnv // {
                WEBUI_PORT = port;
              };
              volumes = [
                "/var/lib/qbittorrent:/config"
                "${cfg.downloadDir}:${cfg.downloadDir}"
              ];
            };
            unitConfig = {
              After = [ "gluetun.service" ];
              Requires = [ "gluetun.service" ];
              BindsTo = [ "gluetun.service" ];
            };
          };
        };

        proxy.services.qbittorrent.port = cfg.webuiPort;

        systemd.services.gluetun.serviceConfig.ExecStartPre = getExe gluetunPreStart;

        systemd.services.gluetun-watchdog = {
          description = "Restart the VPN pod when gluetun is unhealthy";
          serviceConfig = {
            Type = "oneshot";
            ExecStart = getExe gluetunWatchdog;
          };
        };

        systemd.timers.gluetun-watchdog = {
          wantedBy = [ "timers.target" ];
          timerConfig = {
            OnCalendar = "*:0/2";
            AccuracySec = "30s";
          };
        };

        systemd.services.qbittorrent-refresh = {
          serviceConfig = {
            Type = "oneshot";
            ExecStart = "${getExe' pkgs.systemd "systemctl"} restart vpn-pod.service";
          };
        };

        systemd.timers.qbittorrent-refresh = {
          wantedBy = [ "timers.target" ];
          timerConfig = {
            OnCalendar = "daily";
            Persistent = true;
            RandomizedDelaySec = "5m";
          };
        };

        media.directories = {
          "/var/lib/gluetun".mode = "0750";
          "/var/lib/qbittorrent".mode = "0755";
          ${cfg.downloadDir} = { };
        };
      };
    };
}
