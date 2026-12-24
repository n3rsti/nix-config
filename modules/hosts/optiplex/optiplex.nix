{
  inputs,
  self,
  mkNixosSystem,
  ...
}:
{
  flake.nixosConfigurations.optiplex = mkNixosSystem {
    system = "x86_64-linux";

    modules = [
      inputs.disko.nixosModules.disko
      ./_minecraft-proxy.nix
      self.nixosModules.pi-hole
      self.nixosModules.flaresolverr
      self.nixosModules.prowlarr
      self.nixosModules.monitoring-agent
      self.nixosModules.server-profile
      self.nixosModules.comin
      self.nixosModules.ssh-agent
      (
        { pkgs, ... }:
        {
          boot = {
            initrd.availableKernelModules = [
              "ahci"
              "ehci_pci"
              "sd_mod"
              "usbhid"
              "usb_storage"
              "xhci_pci"
            ];
            kernelModules = [ "kvm-intel" ];
          };

          home-manager.users.n3rsti = {
            imports = [
              self.homeModules.base
            ];

            home.stateVersion = "26.05";
          };

          disko.devices.disk.main = {
            device = "/dev/sda";
            type = "disk";
            content = {
              type = "gpt";
              partitions = {
                ESP = {
                  type = "EF00";
                  size = "1G";
                  content = {
                    type = "filesystem";
                    format = "vfat";
                    mountpoint = "/boot";
                    mountOptions = [ "umask=0077" ];
                  };
                };

                root = {
                  size = "100%";
                  content = {
                    type = "filesystem";
                    format = "ext4";
                    mountpoint = "/";
                  };
                };
              };
            };
          };

          networking = {
            hostName = "optiplex";
            networkmanager.enable = true;
            firewall.allowedTCPPorts = [
              22
              25565
              80
              443
            ];
          };

          sops = {
            defaultSopsFile = ../../../secrets/secrets.yaml;
            age.keyFile = "/var/lib/sops-nix/key.txt";
            age.generateKey = true;
          };

          users.users.n3rsti = {
            shell = pkgs.zsh;
            isNormalUser = true;
            extraGroups = [ "wheel" ];
            openssh.authorizedKeys.keyFiles = [
              ../../../keys/id_pc.pub
              ../../../keys/id_laptop.pub
            ];
          };

          nix.settings.experimental-features = [
            "nix-command"
            "flakes"
          ];

          security.acme = {
            acceptTerms = true;
            defaults.email = "n3rsti@protonmail.com";
          };

          services.nginx = {
            enable = true;
            recommendedProxySettings = true;

            #   virtualHosts."nextcloud.kwitucki.com" = {
            #     enableACME = true;
            #     forceSSL = true;
            #
            #     locations."/" = {
            #       proxyPass = "http://192.168.0.8:80";
            #       extraConfig = "client_max_body_size 10G;";
            #     };
            #   };
            #
            #   virtualHosts."immich.kwitucki.com" = {
            #     enableACME = true;
            #     forceSSL = true;
            #
            #     locations."/" = {
            #       proxyPass = "http://192.168.0.8:2283";
            #       proxyWebsockets = true;
            #
            #       extraConfig = ''
            #         client_max_body_size 10G;
            #         proxy_request_buffering off;
            #       '';
            #     };
            #   };
            #
            #   virtualHosts."jellyfin.kwitucki.com" = {
            #     enableACME = true;
            #     forceSSL = true;
            #
            #     locations."/" = {
            #       proxyPass = "http://192.168.0.8:8096";
            #       proxyWebsockets = true;
            #     };
            #   };
            #
            #   virtualHosts."jellyseerr.kwitucki.com" = {
            #     enableACME = true;
            #     forceSSL = true;
            #
            #     locations."/" = {
            #       proxyPass = "http://192.168.0.8:5055";
            #       proxyWebsockets = true;
            #     };
            #   };
          };

          environment.systemPackages = [ pkgs.git ];
          system.stateVersion = "26.05";
        }
      )
    ];
  };
}
