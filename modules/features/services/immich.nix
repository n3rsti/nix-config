{
  flake.nixosModules.immich = { pkgs, ... }: {

    services.immich = {
      enable = true;
      host = "0.0.0.0";
      openFirewall = true;
      package = pkgs.unstable.immich;
      mediaLocation = "/srv/storage/immich";

      environment = {
        IMMICH_TELEMETRY_INCLUDE = "all";

        # These are the defaults, but making them explicit is useful.
        IMMICH_API_METRICS_PORT = "8081";
        IMMICH_MICROSERVICES_METRICS_PORT = "8082";
      };
    };

    systemd.services.immich-server.unitConfig.RequiresMountsFor = [ "/srv/storage/immich" ];

    services.tailscaleServe.apps.immich.target = "http://localhost:2283";

    services.postgresqlBackup.databases = [ "immich" ];

    sops.secrets.borgbackup_passphrase_immich = { };

    services.borgbackup.jobs.immich-backup = {
      paths = [
        "/var/lib/immich"
        "/srv/storage/immich"
      ];
      encryption = {
        mode = "repokey-blake2";
        passCommand = "cat /run/secrets/borgbackup_passphrase_immich";
      };
      environment.BORG_RSH = "ssh -p 23 -i /run/secrets/hetzner_storagebox";
      repo = "u557087@u557087.your-storagebox.de:./backups/immich";
      compression = "auto,zstd";
      startAt = "daily";
      prune.keep = {
        within = "7d";
        daily = 7;
        weekly = 4;
        monthly = 3;
        yearly = 1;
      };
    };

    systemd.services."borgbackup-job-immich-backup".unitConfig.RequiresMountsFor = [
      "/srv/storage/immich"
    ];
  };
}
