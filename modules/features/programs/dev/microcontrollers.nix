{
  flake.homeModules.microcontrollers = { pkgs, ... }: {
    home.packages = with pkgs; [
      arduino-ide
      arduino-cli
      stlink
      dfu-util
      arduino-language-server
    ];
  };
  flake.nixosModules.microcontrollers = { pkgs, ... }: {
    services.udev.packages = with pkgs; [
      openocd
      stlink
    ];

    programs.pulseview = {
      enable = true;
      package = pkgs.unstable.pulseview;
    };
    environment.systemPackages = [ pkgs.sigrok-cli ];
  };
}
