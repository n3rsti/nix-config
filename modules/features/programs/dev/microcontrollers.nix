{
  flake.homeModules.microcontrollers = { pkgs, ... }: {
    home.packages = with pkgs; [
      arduino-ide
      arduino-cli
      stlink
      dfu-util
      arduino-language-server
      unstable.kicad
    ];
  };
  flake.nixosModules.microcontrollers = { pkgs, ... }: {
    services.udev.packages = with pkgs; [
      openocd
      stlink
      libsigrok
    ];

    environment.systemPackages = [ pkgs.sigrok-cli ];
  };
}
