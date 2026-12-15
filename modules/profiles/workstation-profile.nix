{ self, ... }:
{
  flake.nixosModules.workstation-profile = { lib, ... }: {
    imports = [
      self.nixosModules.base
      self.nixosModules.boot
      self.nixosModules.desktop
      self.nixosModules.gaming
      self.nixosModules.mobile-devices
      self.nixosModules.networking
      self.nixosModules.avahi
      self.nixosModules.kdeconnect
      self.nixosModules.localsend
      self.nixosModules.tailscale-client
      self.nixosModules.zerotier
      self.nixosModules.docker
      self.nixosModules.librepods
      self.nixosModules.hyprland
      self.nixosModules.binary-cache
      self.nixosModules.appimage
      self.nixosModules.comin-desktop
    ];

    nixpkgs.config.android_sdk.accept_license = true;

    services.displayManager.defaultSession = lib.mkDefault "hyprland-uwsm";
  };

  flake.homeModules.workstation-profile = { pkgs, ... }: {
    imports = [
      self.homeModules.base
      self.homeModules.dev
      self.homeModules.apps
      self.homeModules.hyprland
      self.homeModules.noctalia
      self.homeModules.walker
      self.homeModules.rdp
    ];

    home.packages = with pkgs; [
      snx-rs
    ];
  };
}
