{
  flake.homeModules.opencode =
    { pkgs, ... }:
    {
      programs.opencode = {
        enable = true;
        package = pkgs.unstable.opencode;
        enableMcpIntegration = true;

        settings = {
          permission = {
            webfetch = "allow";
            websearch = "allow";
            bash = "ask";
          };
        };

        extraPackages = [
          pkgs.mcp-nixos
        ];
      };

      programs.mcp = {
        enable = true;

        servers.nixos.command = "mcp-nixos";
      };

      home.packages = with pkgs; [
        pdfgrep
        ocrmypdf
        qpdf
        mupdf

        unstable.opencode-desktop
      ];
    };
}
