{
  inputs,
  self,
  mkNixosSystem,
  ...
}:
{
  flake.nixosConfigurations.laptop = mkNixosSystem {
    system = "x86_64-linux";

    modules = [
      self.nixosModules.workstation-profile
      self.nixosModules.n3rsti
      self.nixosModules.swap
      self.nixosModules.intel
      self.nixosModules.backlight
      self.nixosModules.power-management
      self.nixosModules.microcontrollers
      inputs.nixos-hardware.nixosModules.lenovo-thinkpad-t490
      ./_hardware-configuration.nix

      (
        { pkgs, ... }:
        {
          boot.kernelParams = [ "psmouse.synaptics_intertouch=1" ];

          home-manager.users.n3rsti =
            { config, ... }:
            {
              imports = [
                self.homeModules.n3rsti
                self.homeModules.sops
                self.homeModules.microcontrollers
              ];

              sops.secrets.id_laptop = {
                path = "${config.home.homeDirectory}/.ssh/id_ed25519";
                mode = "0600";
              };
            };

          networking.hostName = "laptop";

          environment.systemPackages = with pkgs; [
            moonlight-qt
          ];
          services.tlp.settings = {
            SATA_LINKPWR_ON_AC = "max_performance";
            SATA_LINKPWR_ON_BAT = "max_performance";
          };

          system.stateVersion = "24.11";
        }
      )
    ];
  };
}
