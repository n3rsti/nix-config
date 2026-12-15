{ self, ... }:
{
  flake.nixosModules.networking =
    { ... }:
    {
      imports = [
        self.nixosModules.networkmanager
        self.nixosModules.ssh-agent
      ];

      home-manager.sharedModules = [
        self.homeModules.networking
      ];
    };

  flake.homeModules.networking = { ... }: {
    imports = [
      self.homeModules.networkmanager
    ];
  };
}
