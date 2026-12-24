{
  flake.nixosModules.monitoring-agent =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      inherit (import ./_monitoring.nix) hosts apps;
      host = config.networking.hostName;
      local = host == "server";
      exporters = lib.filterAttrs (_: app: app.host == host) apps;
      address = if local then "127.0.0.1" else "0.0.0.0";
      python = pkgs.python3.withPackages (p: [ p.pyyaml ]);
      # Extract only the API key inside the sandbox. Never put it in a Nix expression or argv.
      launch = pkgs.writeText "start-exportarr.py" ''
        import os, sys, pathlib, xml.etree.ElementTree as ET
        import yaml

        binary, app = sys.argv[1:]
        path = pathlib.Path(os.environ["CREDENTIALS_DIRECTORY"]) / "config"
        if app == "bazarr":
            key = yaml.safe_load(path.read_text())["auth"]["apikey"]
        else:
            key = ET.parse(path).findtext("ApiKey")
        if not key:
            sys.exit("Missing API key for " + app)
        os.environ["API_KEY"] = key.strip()
        os.execv(binary, [binary, app])
      '';
      restrict = {
        IPAddressDeny = "any";
        IPAddressAllow = [ "localhost" ] ++ lib.optional (!local) hosts.server;
      };
    in
    {
      services.nginx.statusPage = true;
      services.prometheus.exporters = {
        node = {
          enable = true;
          listenAddress = address;
          port = 9100;
          enabledCollectors = [ "systemd" ];
          extraFlags = [ "--collector.systemd.enable-restarts-metrics" ];
        };
        nginx = {
          enable = true;
          listenAddress = address;
          port = 9113;
        };
        pihole = lib.mkIf (!local) {
          enable = true;
          piholeHostname = "127.0.0.1";
          piholePort = 8084;
          port = 9617;
        };
      }
      // lib.mapAttrs' (
        name: app:
        lib.nameValuePair "exportarr-${name}" {
          enable = true;
          inherit (app) port;
          url = config.services.tailscaleServe.apps.${name}.target;
          environment.INTERFACE = address;
        }
      ) exporters;

      sops.secrets.pihole_app_password = lib.mkIf (!local) { };
      systemd.services = {
        prometheus-node-exporter.serviceConfig = restrict;
        prometheus-nginx-exporter.serviceConfig = restrict;
        prometheus-pihole-exporter = lib.mkIf (!local) {
          serviceConfig = restrict // {
            LoadCredential = "password:${config.sops.secrets.pihole_app_password.path}";
          };
          environment.PIHOLE_PASSWORD_FILE = "%d/password";
        };
      }
      // lib.mapAttrs' (
        name: app:
        lib.nameValuePair "prometheus-exportarr-${name}-exporter" {
          after = [ "${name}.service" ];
          serviceConfig = restrict // {
            LoadCredential = lib.mkForce "config:${app.config}";
            ExecStart = lib.mkForce "${python}/bin/python ${launch} ${pkgs.exportarr}/bin/exportarr ${name}";
            RestartSec = "30s";
          };
        }
      ) exporters;

      services.alloy = {
        enable = true;
        extraFlags = [ "--disable-reporting" ];
      };
      environment.etc."alloy/config.alloy".text = ''
        loki.relabel "units" {
          forward_to = []
          rule {
            source_labels = ["__journal__systemd_unit"]
            target_label = "unit"
          }
          rule {
            source_labels = ["__journal_priority_keyword"]
            target_label = "level"
          }
        }
        loki.source.journal "system" {
          max_age = "6h"
          labels = { host = "${host}", job = "journal" }
          relabel_rules = loki.relabel.units.rules
          forward_to = [loki.write.central.receiver]
        }
        loki.write "central" {
          endpoint {
            url = "http://${if local then "127.0.0.1:3100" else "${hosts.server}:3101"}/loki/api/v1/push"
          }
        }
      '';
    };
}
