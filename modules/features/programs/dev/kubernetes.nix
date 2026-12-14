{
  flake.homeModules.kubernetes = { pkgs, ... }: {
    home.packages = with pkgs; [
      kind
      kubernetes-helm
      minikube
      # kubectl
    ];
  };
}
