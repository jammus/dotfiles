{ pkgs, inputs, ... }:
{
  imports = [ ../modules/dev-container.nix ];

  devContainers.ci-runner = {
    localAddress = "192.168.100.12";
    autoStart = true;
    # Resolve internal names (forge.int.r12.sh) via the internal resolver.
    nameservers = [ "192.168.100.10" ];
    user = {
      name = "runner";
      uid = 1048;
      description = "Runner";
    };
    config = {
      imports = [
        inputs.home-manager.nixosModules.home-manager
        inputs.agenix.nixosModules.default
      ];
      age = {
        secrets = {
          forgejo-runner-token = {
            file = ../secrets/forgejo-runner.token.age;
            owner = "root";
            group = "root";
          };
        };
      };
      # CI builds otherwise accumulate forever in this container's own store,
      # which shares the host's root filesystem.
      nix.settings.auto-optimise-store = true;
      nix.gc = {
        automatic = true;
        dates = "daily";
        options = "--delete-older-than 7d";
      };
      environment.systemPackages = with pkgs; [
        git
        devenv
        nodejs
      ];
      services = {
        openssh.enable = true;
      };
      networking.hosts = {
        "192.168.100.10" = [ "taskmaster" "forge.int.r12.sh" ];
      };
      networking.firewall = {
        enable = true;
        allowedTCPPorts = [ 22 ];
      };
      services.forgejo-runner = {
        package = pkgs.forgejo-runner;
        instances.default = {
          enable = true;
          secrets.server.connections.default = {
            token_url = "/run/agenix/forgejo-runner-token";
          };
          settings = {
            server.connections.default = {
              url = "https://forge.int.r12.sh";
              uuid = "e5db7236-bc68-49c3-891d-d9d12e23ea9c";
            };
            runner = {
              labels = [
                "nixos:host"
              ];
              envs = {
                PATH = "/run/current-system/sw/bin:/usr/bin:/bin";
              };
            };
          };
        };
      };
    };
  };
}
