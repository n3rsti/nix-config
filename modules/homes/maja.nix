{ self, ... }:
{
  flake.homeModules.maja = {
    imports = [
      self.homeModules.apps
    ];

    programs.home-manager.enable = true;

    home.username = "Maja";
    home.homeDirectory = "/home/Maja";
    home.stateVersion = "24.11";
  };
}
