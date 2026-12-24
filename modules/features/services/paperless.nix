{
  flake.nixosModules.paperless =
    {
      pkgs,
      ...
    }:
    {
      # Grafana uses Gotenberg's default port (3000).
      services.gotenberg.port = 3010;

      services.paperless = {
        enable = true;
        mediaDir = "/srv/storage/paperless";
        configureTika = true;
        settings = {
          PAPERLESS_URL = "https://paperless.tail3ce7af.ts.net";
        };
      };

      services.tailscaleServe.apps.paperless.target = "http://127.0.0.1:28981";

      sops.secrets.borgbackup_passphrase_paperless = { };

      services.borgbackup.jobs.paperless-backup = {
        paths = [
          "/var/lib/paperless"
          "/srv/storage/paperless"
        ];
        encryption = {
          mode = "repokey-blake2";
          passCommand = "cat /run/secrets/borgbackup_passphrase_paperless";
        };
        environment.BORG_RSH = "ssh -p 23 -i /run/secrets/hetzner_storagebox";
        repo = "u557087@u557087.your-storagebox.de:./backups/paperless";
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

      systemd.services."borgbackup-job-paperless-backup".unitConfig.RequiresMountsFor = [
        "/srv/storage/paperless"
      ];

      environment.systemPackages = with pkgs; [
        ocrmypdf
      ];
    };
}
