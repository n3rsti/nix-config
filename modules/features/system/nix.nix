{
  flake.nixosModules.nix =
    { lib, ... }:
    {
      nix = {
        buildLogRetention = "30d";
        optimise.automatic = true;
        settings = {
          trusted-users = [
            "n3rsti"
          ];

          experimental-features = [
            "nix-command"
            "flakes"
          ];
          accept-flake-config = true;

          max-jobs = lib.mkDefault 4;
          cores = lib.mkDefault 4;
          download-buffer-size = 1024 * 1024 * 1024; # 1 GiB
        };
      };

      nixpkgs.config.allowUnfree = true;
    };
}
