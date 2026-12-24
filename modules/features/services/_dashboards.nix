{ lib }:
let
  # Grafana uses the existing default Prometheus datasource. Keep its database UID intact.
  loki = {
    type = "loki";
    uid = "homelab-loki";
  };
  dashboard = uid: title: hours: rows: {
    inherit uid title;
    schemaVersion = 39;
    tags = [ "homelab" ];
    refresh = "1m";
    time = {
      from = "now-${hours}";
      to = "now";
    };
    links = [
      {
        type = "dashboards";
        tags = [ "homelab" ];
        asDropdown = true;
        title = "Homelab";
      }
    ];
    inherit
      (
        (lib.foldl'
          (
            acc: row:
            let
              width = 24 / builtins.length row.panels;
            in
            {
              y = acc.y + row.height;
              panels =
                acc.panels
                ++ lib.imap0 (
                  i: p:
                  p
                  // {
                    id = builtins.length acc.panels + i + 1;
                    gridPos = {
                      x = i * width;
                      inherit (acc) y;
                      w = width;
                      h = row.height;
                    };
                  }
                ) row.panels;
            }
          )
          {
            y = 0;
            panels = [ ];
          }
          rows
        )
      )
      panels
      ;
  };
  row = height: panels: { inherit height panels; };
  panel = type: title: unit: expr: legendFormat: {
    inherit type title;
    targets = [
      {
        inherit expr legendFormat;
        refId = "A";
        instant = type == "stat";
      }
    ];
    fieldConfig.defaults = {
      inherit unit;
      color.mode = "palette-classic";
    };
    options =
      if type == "stat" then
        {
          graphMode = "none";
          textMode = "value_and_name";
          reduceOptions = {
            calcs = [ "lastNotNull" ];
            values = false;
          };
        }
      else
        {
          legend = {
            displayMode = "table";
            placement = "bottom";
            calcs = [ "lastNotNull" ];
          };
          tooltip.mode = "multi";
        };
  };
  graph = panel "timeseries";
  stat = panel "stat";
  status =
    title: expr: legend:
    lib.recursiveUpdate (stat title "short" expr legend) {
      options.colorMode = "background";
      fieldConfig.defaults.mappings = [
        {
          type = "value";
          options = {
            "0" = {
              text = "Down";
              color = "red";
            };
            "1" = {
              text = "Up";
              color = "green";
            };
          };
        }
      ];
    };
  logs = title: expr: {
    inherit title;
    type = "logs";
    datasource = loki;
    targets = [
      {
        inherit expr;
        datasource = loki;
        refId = "A";
        queryType = "range";
      }
    ];
    options = {
      showTime = true;
      showLabels = true;
      wrapLogMessage = true;
      sortOrder = "Descending";
    };
  };
  services = ''node_systemd_unit_state{name=~".+[.]service",state="failed"}'';
  backup = "{{backup}}";
  host = "{{host}}";
  instance = "{{instance}}";
  probe = ''probe_success{job=~"blackbox-.+"}'';
in
{
  homelab-system =
    (dashboard "homelab-system" "Hosts & systemd" "12h" [
      (row 4 [
        (status "Node exporters" ''up{job="node"}'' host)
        (stat "Active services" "short"
          ''sum by(host) (node_systemd_unit_state{name=~".+[.]service",state="active"})''
          host
        )
        (stat "Failed services" "short" "sum by(host) (${services})" host)
      ])
      (row 8 [
        (graph "CPU busy" "percent"
          ''100 - avg by(host) (rate(node_cpu_seconds_total{mode="idle"}[5m])) * 100''
          host
        )
        (graph "Memory used" "percent"
          "100 * (1 - node_memory_MemAvailable_bytes / node_memory_MemTotal_bytes)"
          host
        )
        (graph "Local disks used" "percent"
          ''100 * (1 - node_filesystem_avail_bytes{fstype=~"ext4|btrfs|xfs"} / node_filesystem_size_bytes)''
          "{{host}} · {{mountpoint}}"
        )
      ])
      (row 8 [
        (graph "Failed units · empty when healthy" "short" "${services} == 1" "{{host}} · {{name}}")
        (graph "Automatic restarts / hour" "short" "increase(node_systemd_service_restart_total[1h]) > 0"
          "{{host}} · {{name}}"
        )
      ])
      (row 7 [
        (graph "Selected services · active = 1" "short"
          ''node_systemd_unit_state{state="active",name=~"$service"}''
          "{{host}} · {{name}}"
        )
      ])
      (row 6 [
        (status "Nix daemon" ''node_systemd_unit_state{name="nix-daemon.service",state="active"}'' host)
        (graph "Exporter health" "short" ''up{job!~"blackbox-.+"}'' "{{job}} · {{instance}}")
      ])
      (row 9 [ (logs "Builder · daemon journal" ''{host="server",unit="nix-daemon.service"}'') ])
    ])
    // {
      templating.list = [
        {
          type = "query";
          name = "service";
          query = ''label_values(node_systemd_unit_state{name=~".+[.]service"}, name)'';
          multi = true;
          refresh = 1;
          current = {
            text = [ "nginx.service" ];
            value = [ "nginx.service" ];
          };
        }
      ];
    };

  homelab-uptime = dashboard "homelab-uptime" "Uptime & TLS" "24h" [
    (row 7 [ (status "Latest probe" probe instance) ])
    (row 9 [
      (graph "Availability · rolling 24h" "percent" "100 * avg_over_time(probe_success[24h])" instance)
      (graph "Response time" "s" "probe_duration_seconds" instance)
    ])
    (row 9 [
      (graph "HTTP status" "short" "probe_http_status_code" instance)
      (graph "Certificate lifetime" "d" "(probe_ssl_earliest_cert_expiry - time()) / 86400" instance)
    ])
    (row 8 [
      (graph "Firing alerts · empty when healthy" "short" ''ALERTS{alertstate="firing"}''
        "{{alertname}} · {{instance}} {{name}} {{backup}}"
      )
    ])
  ];

  homelab-borg = dashboard "homelab-borg" "Borg backups" "7d" [
    (row 5 [
      (lib.recursiveUpdate (stat "Last completed job" "short" "borg_backup_exit_code" backup) {
        options.colorMode = "background";
        fieldConfig.defaults.mappings = [
          {
            type = "value";
            options."0" = {
              text = "Success";
              color = "green";
            };
          }
          {
            type = "range";
            options = {
              from = 1;
              to = 255;
              result = {
                text = "Failed";
                color = "red";
              };
            };
          }
        ];
      })
    ])
    (row 5 [
      (lib.recursiveUpdate
        (stat "Last successful backup · age" "s" "time() - borg_backup_last_success_timestamp_seconds"
          backup
        )
        {
          fieldConfig.defaults = {
            color.mode = "thresholds";
            thresholds = {
              mode = "absolute";
              steps = [
                {
                  color = "green";
                  value = null;
                }
                {
                  color = "orange";
                  value = 86400;
                }
                {
                  color = "red";
                  value = 93600;
                }
              ];
            };
          };
        }
      )
    ])
    (row 8 [
      (graph "Last attempt · age" "s" "time() - borg_backup_last_attempt_timestamp_seconds" backup)
      (graph "Duration" "s" "borg_backup_duration_seconds" backup)
    ])
    (row 8 [
      (graph "Deduplicated compressed data" "bytes" "borg_repository_size_bytes" backup)
      (graph "Archives" "short" "borg_repository_archive_count" backup)
      (graph "Repository stats · age" "s" "time() - borg_repository_stats_timestamp_seconds" backup)
    ])
    (row 10 [ (logs "Backup journal" ''{unit=~"borg(backup-job|-stats)-.+[.]service"}'') ])
  ];

  homelab-network = dashboard "homelab-network" "Pi-hole & Nginx" "24h" [
    (row 4 [
      (status "Pi-hole blocking" "pihole_status" host)
      (stat "Queries today" "short" "pihole_dns_queries_today" host)
      (stat "Blocked today" "short" "pihole_ads_blocked_today" host)
      (stat "Block rate" "percent" "pihole_ads_percentage_today" host)
    ])
    (row 8 [
      (graph "DNS · forwarded and cached" "short" ''{__name__=~"pihole_queries_(forwarded|cached)"}''
        "{{__name__}}"
      )
      (graph "Unique clients" "short" "pihole_unique_clients" host)
      (graph "Blocklist size" "short" "pihole_domains_being_blocked" host)
    ])
    (row 5 [ (status "Nginx status endpoints" "nginx_up" host) ])
    (row 8 [
      (graph "HTTP requests" "reqps" "rate(nginx_http_requests_total[5m])" host)
      (graph "Nginx connections" "short"
        ''{__name__=~"nginx_connections_(active|reading|writing|waiting)"}''
        "{{host}} · {{__name__}}"
      )
    ])
  ];

  homelab-media = dashboard "homelab-media" "Media · Exportarr" "24h" [
    (row 4 [ (status "Exportarr scrapes" ''up{job="exportarr"}'' "{{app}}") ])
    (row 5 [
      (stat "Movies" "short" "radarr_movie_total" "Radarr")
      (stat "Series" "short" "sonarr_series_total" "Sonarr")
      (stat "Missing subtitles" "short" "bazarr_subtitles_missing_total" "Bazarr")
      (stat "Enabled indexers" "short" "prowlarr_indexer_enabled_total" "Prowlarr")
    ])
    (row 8 [
      (graph "Missing media" "short"
        ''{__name__=~"radarr_movie_missing_total|sonarr_episode_missing_total|bazarr_subtitles_missing_total"}''
        "{{app}}"
      )
      (graph "Download queue" "short" ''sum by(app) ({__name__=~"(radarr|sonarr)_queue_total"})''
        "{{app}}"
      )
    ])
    (row 8 [
      (graph "Indexer response time" "ms" "prowlarr_indexer_average_response_time_ms" "{{indexer}}")
      (graph "Indexer queries / hour" "short" "increase(prowlarr_indexer_queries_total[1h])"
        "{{indexer}}"
      )
    ])
  ];

  homelab-journal =
    (dashboard "homelab-journal" "Service logs" "1h" [
      (row 7 [
        (
          (graph "Journal volume / minute" "short"
            ''sum by(host, level) (count_over_time({host=~"$host",unit=~"$unit"}[1m]))''
            "{{host}} · {{level}}"
          )
          // {
            datasource = loki;
          }
        )
      ])
      (row 20 [
        (logs "Journal · filter by host, unit and text" ''{host=~"$host",unit=~"$unit"} |= ''${search:json}'')
      ])
    ])
    // {
      templating.list =
        map
          (name: {
            inherit name;
            type = "query";
            datasource = loki;
            query = "label_values(${name})";
            multi = true;
            includeAll = true;
            allValue = ".+";
            current = {
              text = "All";
              value = "$__all";
            };
            refresh = 1;
          })
          [
            "host"
            "unit"
          ]
        ++ [
          {
            type = "textbox";
            name = "search";
            current = {
              text = "";
              value = "";
            };
          }
        ];
    };
}
