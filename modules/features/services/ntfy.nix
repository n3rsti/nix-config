{
  flake.nixosModules.ntfy = {
    services.ntfy-sh = {
      enable = true;
      settings = {
        base-url = "https://ntfy.tail3ce7af.ts.net";
        listen-http = "127.0.0.1:2586";
        behind-proxy = true;
        enable-login = false;
      };
    };

    # Alertmanager publishes directly on loopback. Tailnet clients can only read.
    services.tailscaleServe.apps.ntfy.target = "http://127.0.0.1:2587";
    services.nginx.virtualHosts."ntfy-reader" = {
      listen = [
        {
          addr = "127.0.0.1";
          port = 2587;
        }
      ];
      locations."/" = {
        proxyPass = "http://127.0.0.1:2586";
        proxyWebsockets = true;
        extraConfig = ''
          limit_except GET { deny all; }
          proxy_buffering off;
          proxy_read_timeout 1h;
        '';
      };
      locations."~* /(publish|send|trigger)/?$".return = "403";
    };

    services.prometheus = {
      alertmanagers = [ { static_configs = [ { targets = [ "127.0.0.1:9093" ]; } ]; } ];
      alertmanager = {
        enable = true;
        listenAddress = "127.0.0.1";
        extraFlags = [ "--cluster.listen-address=" ];
        configuration = {
          route = {
            receiver = "ntfy";
            group_by = [
              "alertname"
              "host"
            ];
            group_wait = "30s";
            group_interval = "5m";
            repeat_interval = "6h";
          };
          receivers = [
            {
              name = "ntfy";
              webhook_configs = [
                {
                  url = "http://127.0.0.1:2586/homelab?template=alertmanager";
                  send_resolved = true;
                }
              ];
            }
          ];
        };
      };
    };
  };
}
