{
  flake.nixosModules.grafana =
    {
      config,
      pkgs,
      lib,
      ...
    }:
    let
      dashboards = import ./_dashboards.nix { inherit lib; };
    in
    {
      services.grafana = {
        enable = true;

        settings = {
          server = {
            http_addr = "127.0.0.1";
            http_port = 3000;
          };
          security = {
            secret_key = "$__file{${config.sops.secrets.grafana_secret_key.path}}";
          };
        };

        provision = {
          enable = true;

          datasources.settings.datasources = [
            {
              name = "Prometheus";
              type = "prometheus";
              url = "http://127.0.0.1:9090";
              isDefault = true;
            }
            {
              name = "Loki";
              uid = "homelab-loki";
              type = "loki";
              access = "proxy";
              url = "http://127.0.0.1:3100";
            }
          ];
          dashboards.settings.providers = [
            {
              name = "Homelab";
              folder = "Homelab";
              allowUiUpdates = true;
              options.path = pkgs.linkFarm "homelab-dashboards" (
                lib.mapAttrsToList (uid: dashboard: {
                  name = "${uid}.json";
                  path = pkgs.writeText "${uid}.json" (builtins.toJSON dashboard);
                }) dashboards
              );
            }
          ];
        };
      };

      services.tailscaleServe.apps.grafana.target = "http://localhost:3000";

      sops.secrets.grafana_secret_key = {
        owner = "grafana";
        group = "grafana";
        mode = "0400";
      };
    };
}
