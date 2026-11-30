{
  flake.homeModules.microcontrollers = { pkgs, ... }: {
    home.packages = with pkgs; [
      arduino-ide
      arduino-cli
      stlink
      dfu-util
    ];
  };
  flake.nixosModules.microcontrollers = { pkgs, ... }: {
    services.udev.packages = with pkgs; [
      openocd
      stlink
    ];
  };
}
