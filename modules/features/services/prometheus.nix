{
  flake.nixosModules.prometheus =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      inherit (import ./_monitoring.nix) hosts apps;
      target = host: port: {
        targets = [ "${if host == "server" then "127.0.0.1" else hosts.${host}}:${toString port}" ];
        labels = { inherit host; };
      };
      scrape = job_name: static_configs: { inherit job_name static_configs; };
      both = port: map (host: target host port) (builtins.attrNames hosts);
      tailnet =
        lib.mapAttrsToList (_: app: app.serviceName) (
          lib.filterAttrs (name: app: app.enable && name != "uptime-kuma") config.services.tailscaleServe.apps
        )
        ++ [
          "pihole"
          "prowlarr"
        ];
      probe = module: targets: {
        job_name = "blackbox-${module}";
        metrics_path = "/probe";
        scrape_interval = "1m";
        scrape_timeout = "20s";
        params.module = [ module ];
        static_configs = [ { inherit targets; } ];
        relabel_configs = [
          {
            source_labels = [ "__address__" ];
            target_label = "__param_target";
          }
          {
            source_labels = [ "__param_target" ];
            target_label = "instance";
          }
          {
            target_label = "__address__";
            replacement = "127.0.0.1:9115";
          }
        ];
      };
      alert = name: expr: duration: summary: {
        alert = name;
        inherit expr;
        for = duration;
        labels.severity = "warning";
        annotations = { inherit summary; };
      };
    in
    {
      services.prometheus = {
        enable = true;
        listenAddress = "127.0.0.1";
        globalConfig.scrape_interval = "15s";
        exporters.blackbox = {
          enable = true;
          listenAddress = "127.0.0.1";
          port = 9115;
          configFile = pkgs.writeText "blackbox.yml" (
            builtins.toJSON {
              modules = {
                https = {
                  prober = "http";
                  timeout = "15s";
                  http = {
                    preferred_ip_protocol = "ip4";
                    fail_if_not_ssl = true;
                    valid_status_codes = [
                      200
                      204
                      401
                      403
                    ];
                  };
                };
                tcp = {
                  prober = "tcp";
                  timeout = "5s";
                };
                dns = {
                  prober = "dns";
                  timeout = "5s";
                  dns = {
                    query_name = "example.org";
                    query_type = "A";
                    preferred_ip_protocol = "ip4";
                    valid_rcodes = [ "NOERROR" ];
                  };
                };
              };
            }
          );
        };
        scrapeConfigs = [
          (scrape "node" (both 9100))
          (scrape "nginx" (both 9113))
          (scrape "pihole" [ (target "optiplex" 9617) ])
          (scrape "immich-api" [ (target "server" 8081) ])
          (scrape "immich-microservices" [ (target "server" 8082) ])
          (scrape "loki" [ (target "server" 3100) ])
          (scrape "alertmanager" [ (target "server" 9093) ])
          {
            job_name = "exportarr";
            scrape_interval = "2m";
            scrape_timeout = "90s";
            static_configs = lib.mapAttrsToList (
              app: cfg:
              (target cfg.host cfg.port)
              // {
                labels = {
                  inherit app;
                  inherit (cfg) host;
                };
              }
            ) apps;
          }
          (probe "https" (
            map (name: "https://${name}.tail3ce7af.ts.net/") tailnet
            ++ map (name: "https://${name}.kwitucki.com/") [
              "nextcloud"
              "immich"
              "jellyfin"
              "jellyseerr"
            ]
          ))
          (probe "tcp" [
            "127.0.0.1:25565"
            "${hosts.optiplex}:25565"
          ])
          (probe "dns" [ "${hosts.optiplex}:53" ])
        ];
        rules = [
          (builtins.toJSON {
            groups = [
              {
                name = "homelab";
                rules = [
                  (alert "TargetDown" "up == 0" "5m" "{{ $labels.job }} unavailable at {{ $labels.instance }}")
                  (alert "ProbeFailed" "probe_success == 0" "3m" "Probe failed: {{ $labels.instance }}")
                  (alert "CertificateExpiring" "probe_ssl_earliest_cert_expiry - time() < 7 * 86400" "1h"
                    "TLS expires within a week: {{ $labels.instance }}"
                  )
                  (alert "ServiceFailed" ''node_systemd_unit_state{state="failed",name=~".+[.]service"} == 1'' "3m"
                    "{{ $labels.host }}: {{ $labels.name }} failed"
                  )
                  (alert "ServiceRestartLoop" "increase(node_systemd_service_restart_total[10m]) >= 5" "2m"
                    "{{ $labels.host }}: {{ $labels.name }} repeatedly restarting"
                  )
                  (alert "LogCollectorStopped" ''node_systemd_unit_state{name="alloy.service",state="active"} == 0''
                    "5m"
                    "{{ $labels.host }}: Alloy stopped"
                  )
                  (alert "NginxStatusUnavailable" "nginx_up == 0" "5m" "{{ $labels.host }}: nginx status unavailable")
                  (alert "ArrUnavailable" ''{job="exportarr",__name__=~".+_system_status"} == 0'' "5m"
                    "{{ $labels.app }} API unavailable"
                  )
                  (alert "PiHoleUnavailable" "absent(pihole_dns_queries_today)" "10m"
                    "Pi-hole query statistics missing"
                  )
                  (alert "BackupFailed" "borg_backup_exit_code != 0" "2m" "{{ $labels.backup }} backup failed")
                  (alert "BackupOverdue" "time() - borg_backup_last_success_timestamp_seconds > 26 * 3600" "10m"
                    "{{ $labels.backup }} has no successful backup in 26h"
                  )
                  (alert "BackupRunningTooLong"
                    "(time() - borg_backup_last_attempt_timestamp_seconds > 6 * 3600) unless (borg_backup_last_finish_timestamp_seconds >= borg_backup_last_attempt_timestamp_seconds)"
                    "5m"
                    "{{ $labels.backup }} hasn't finished after six hours"
                  )
                  (alert "BackupMetricsError" "node_textfile_scrape_error == 1" "5m"
                    "{{ $labels.host }}: textfile metrics unreadable"
                  )
                ]
                ++ lib.mapAttrsToList (
                  name: _:
                  alert "BackupNeverReported" ''absent(borg_backup_last_success_timestamp_seconds{backup="${name}"})''
                    "26h"
                    "${name} has not reported a successful backup"
                ) config.services.borgbackup.jobs;
              }
            ];
          })
        ];
      };
    };
}
