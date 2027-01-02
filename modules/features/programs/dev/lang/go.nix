{
  flake.homeModules.go = { pkgs, ... }: {
    home.packages = with pkgs; [
      gopls
      delve
      golangci-lint
    ];

    programs.go = {
      enable = true;
      telemetry.mode = "off";
    };
  };
}
