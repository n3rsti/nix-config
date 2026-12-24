{
  flake.nixosModules.borg-monitoring =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      dir = "/var/lib/borg-metrics";
      # Use separate files so a failed run cannot erase the last success.
      record = pkgs.writeShellScript "borg-record" ''
        set -eu
        cd ${dir}
        job=$1
        now=$(${pkgs.coreutils}/bin/date +%s)
        write() {
          local name="$job-$1.prom"
          ${pkgs.coreutils}/bin/cat > "$name.tmp"
          ${pkgs.coreutils}/bin/mv -f "$name.tmp" "$name"
        }
        metric() {
          printf 'borg_%s{backup="%s"} %s\n' "$1" "$job" "$2"
        }
        case "$2" in
          start)
            echo "$now" > "$job.start"
            metric backup_last_attempt_timestamp_seconds "$now" | write attempt
            ;;
          finish)
            code=1
            if [[ "$SERVICE_RESULT" == success ]]; then
              code=0
              metric backup_last_success_timestamp_seconds "$now" | write success
            elif [[ "''${EXIT_STATUS:-}" =~ ^[1-9][0-9]*$ ]]; then
              code=$EXIT_STATUS
            fi
            {
              metric backup_exit_code "$code"
              metric backup_last_finish_timestamp_seconds "$now"
              if [[ -s "$job.start" ]]; then
                start=$(<"$job.start")
                metric backup_duration_seconds "$((now-start))"
              fi
            } | write result
            ;;
          stats)
            # Use the generated wrapper: same repo, SSH key and passcommand as the job.
            borg=/run/current-system/sw/bin/borg-job-$job
            info=$("$borg" info --json)
            archives=$("$borg" list --json)
            size=$(${pkgs.jq}/bin/jq -er '.cache.stats.unique_csize | numbers' <<< "$info")
            count=$(${pkgs.jq}/bin/jq -er '.archives | arrays | length' <<< "$archives")
            {
              metric repository_size_bytes "$size"
              metric repository_archive_count "$count"
              metric repository_stats_timestamp_seconds "$now"
            } | write stats
            ;;
        esac
      '';
      servicesFor = name: _: {
        "borgbackup-job-${name}" = {
          onSuccess = [ "borg-stats-${name}.service" ];
          serviceConfig = {
            ReadWritePaths = [ dir ];
            ExecStartPre = [ "-${record} ${name} start" ];
            ExecStopPost = [ "-${record} ${name} finish" ];
          };
        };
        "borg-stats-${name}" = {
          description = "Collect Borg repository statistics for ${name}";
          path = [
            pkgs.openssh
            pkgs.coreutils
          ];
          serviceConfig = {
            Type = "oneshot";
            ExecStart = "${record} ${name} stats";
            TimeoutStartSec = "10min";
          };
        };
      };
    in
    {
      systemd.tmpfiles.rules = [ "d ${dir} 0755 root root -" ];
      services.prometheus.exporters.node = {
        enabledCollectors = [ "textfile" ];
        extraFlags = [ "--collector.textfile.directory=${dir}" ];
      };
      systemd.services = lib.mkMerge (lib.mapAttrsToList servicesFor config.services.borgbackup.jobs);
    };
}
