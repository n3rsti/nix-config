{ self, ... }:
{
  flake.homeModules.cli =
    {
      pkgs,
      config,
      ...
    }:
    {
      imports = [
        self.homeModules.tmux
      ];

      home.packages = with pkgs; [
        bc
        duf
        fd
        jq
        lsof
        netcat-gnu
        nmap
        ripgrep
        television # tv
        tree
        unzip
        websocat
        wget
        zip
        gnumake
        exfatprogs
        parted
        dmidecode
        usbutils
        vulkan-tools
        man
        man-pages
        man-pages-posix
        file
        openssl
        firejail
        smartmontools # smartctl etc.
        lazygit
        hunk
      ];

      programs = {
        btop.enable = true;
        fastfetch.enable = true;
        fzf = {
          enable = true;
          enableZshIntegration = config.programs.zsh.enable;
        };
        eza = {
          enable = true;
          enableZshIntegration = config.programs.zsh.enable;
        };
        bat.enable = true;
      };
    };
}
