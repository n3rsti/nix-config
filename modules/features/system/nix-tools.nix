{
  flake.nixosModules.nix-tools = { pkgs, ... }: {
    programs = {
      nh = {
        enable = true;
        flake = "/etc/nixos";
        clean = {
          enable = true;
          extraArgs = "--keep 5 --keep-since 7d --no-gcroots";
        };
      };

      nix-ld.enable = true;

      direnv = {
        enable = true;
        nix-direnv.enable = true;
      };
    };

    environment.systemPackages = with pkgs; [
      nix-tree
    ];
  };
}
