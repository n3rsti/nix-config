{
  flake.homeModules.noctalia =
    {
      pkgs,
      config,
      dotfilesPath,
      ...
    }:
    let
      link = path: config.lib.file.mkOutOfStoreSymlink "${dotfilesPath}/noctalia/${path}";
    in
    {
      home.packages = with pkgs; [
        ddcutil # Monitor brightness
        tesseract # OCR Engine
        zbar # QR/barcode scanning
        translate-shell # OCR Translation
        gpu-screen-recorder # For noctalia-shell
      ];

      programs.noctalia = {
        enable = true;
        systemd.enable = true;
      };

      systemd.user.services.noctalia.Unit.ConditionEnvironment = "XDG_CURRENT_DESKTOP=Hyprland";

      xdg.configFile = {
        "noctalia/settings.toml".source = link "settings.toml";
        "noctalia/palettes" = {
          source = link "palettes";
          recursive = true;
        };
      };
    };
}
