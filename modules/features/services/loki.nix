{
  flake.nixosModules.loki =
    let
      inherit (import ./_monitoring.nix) hosts;
    in
    {
      services.loki = {
        enable = true;
        configuration = {
          auth_enabled = false;
          server = {
            http_listen_address = "127.0.0.1";
            http_listen_port = 3100;
            grpc_listen_address = "127.0.0.1";
          };
          frontend.address = "127.0.0.1";
          common = {
            instance_addr = "127.0.0.1";
            path_prefix = "/var/lib/loki";
            replication_factor = 1;
            ring = {
              instance_addr = "127.0.0.1";
              kvstore.store = "inmemory";
            };
            storage.filesystem = {
              chunks_directory = "/var/lib/loki/chunks";
              rules_directory = "/var/lib/loki/rules";
            };
          };
          schema_config.configs = [
            {
              from = "2024-01-01";
              store = "tsdb";
              object_store = "filesystem";
              schema = "v13";
              index = {
                prefix = "index_";
                period = "24h";
              };
            }
          ];
          compactor = {
            working_directory = "/var/lib/loki/compactor";
            retention_enabled = true;
            delete_request_store = "filesystem";
          };
          limits_config.retention_period = "336h";
          analytics.reporting_enabled = false;
        };
      };

      # Only accept pushes from the other collector. Queries stay on loopback.
      services.nginx.virtualHosts."loki-ingest" = {
        listen = [
          {
            addr = "0.0.0.0";
            port = 3101;
          }
        ];
        locations."= /loki/api/v1/push" = {
          proxyPass = "http://127.0.0.1:3100";
          extraConfig = ''
            allow ${hosts.optiplex};
            deny all;
            client_max_body_size 8m;
          '';
        };
        locations."/".return = "404";
      };
    };
}
