{
  # Tailnet IPv4 addresses, independent of DHCP, MagicDNS and IPv6 preference.
  hosts = {
    server = "100.72.98.44";
    optiplex = "100.77.193.76";
  };
  apps = {
    sonarr = {
      host = "server";
      port = 9708;
      config = "/var/lib/sonarr/.config/NzbDrone/config.xml";
    };
    radarr = {
      host = "server";
      port = 9709;
      config = "/var/lib/radarr/.config/Radarr/config.xml";
    };
    bazarr = {
      host = "server";
      port = 9710;
      config = "/var/lib/bazarr/config/config.yaml";
    };
    prowlarr = {
      host = "optiplex";
      port = 9711;
      config = "/var/lib/prowlarr/config.xml";
    };
  };
}
