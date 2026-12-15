{ self, ... }: {
  flake.nixosModules.gaming = _: {
    programs = {
      steam = {
        enable = true;
        remotePlay.openFirewall = true;
        dedicatedServer.openFirewall = true;
      };

      gamemode = {
        enable = true;
        settings.general.disable_splitlock = 0;
      };
      gamescope.enable = true;
    };

    users.groups.lutrisgames = { };

    systemd.tmpfiles.settings."10-lutris-games" = {
      "/srv/games".d = {
        user = "root";
        group = "lutrisgames";
        mode = "2775";
      };

      "/srv/games/lutris".d = {
        user = "root";
        group = "lutrisgames";
        mode = "2775";
      };
    };

    home-manager.sharedModules = [
      self.homeModules.gaming
    ];
  };

  flake.homeModules.gaming =
    { pkgs, ... }:
    {
      programs = {
        mangohud.enable = true;
        lutris.enable = true;
        prismlauncher = {
          enable = true;
          package = pkgs.prismlauncher;
        };
      };

      home.packages = with pkgs; [
        mangojuice # Control mangohud
        wineWow64Packages.staging
        unstable.winetricks
        protonup-ng # Proton utilities
        r2modman # mod manager for games
      ];

      home.sessionVariables = {
        STEAM_EXTRA_COMPAT_TOOLS_PATHS = "$HOME/.steam/root/compatibilitytools.d";
      };
    };
}
