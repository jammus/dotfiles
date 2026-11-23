{ pkgs, inputs, lib, ... }:

let
  lightpanda = pkgs.callPackage ../packages/lightpanda/package.nix { };

  # Agent containers do not inherit host specialArgs, so inputs is threaded in.
  agentContainerModule = import ../modules/agent-container.nix { inherit inputs; };

  # Outbound allow-list for container that default deny
  allowedDomains = [
    "cache.nixos.org"
    "nix-community.cachix.org"
    "devenv.cachix.org"
    "api.anthropic.com"
    "console.anthropic.com"
    "github.com"
    "api.github.com"
    "raw.githubusercontent.com"
    "nixos.org"
    "channels.nixos.org"
    "codeload.github.com"
    "files.pythonhosted.org"
    "static.crates.io"
    "huggingface.co"
    "cas-server.xethub.hf.co"
    "transfer.xethub.hf.co"
    "pypi.org"
    "registry.npmjs.org"
    "repo1.maven.org"
    "repo.clojars.org"
    "openrouter.ai"
    "pi.dev"
    "api.deepseek.com"
  ];

  allowedIps = [
    "192.168.88.0/24"
    "192.168.100.0/24"
  ];

  # Everything an agent container shares; only the arguments differ.
  mkAgent =
    {
      localAddress,
      uid ? 1047,
      autoStart ? false,
      nameservers ? [ ],
      agentContainer ? { },
    }:
    {
      inherit localAddress autoStart nameservers;

      user = {
        name = "agent";
        inherit uid;
        groups = [ "agents" ];
        description = "Agent";
        linger = true;
      };

      config = {
        imports = [ agentContainerModule ];
        inherit agentContainer;
      };
    };

  # claws and little-guy are identical apart from their address.
  mkClaw = localAddress: mkAgent {
    inherit localAddress;
    uid = 1049;
    autoStart = true;
    agentContainer = {
      extraHomeModules = [ ../home/claws.nix ];
      extraPackages = [
        lightpanda
        pkgs.uv
      ];
    };
  };

  devContainers = {
    agent-host = (mkAgent {
      localAddress = "192.168.100.11";
    }) // {
      enableFirewallFiltering = true;
      inherit allowedDomains allowedIps;
    };

    # Public DNS: not firewall filtered, meant to reach what the internal
    # resolver blocks.
    research = mkAgent {
      localAddress = "192.168.100.13";
      nameservers = [ "1.1.1.1" ];
    };

    pi = mkAgent {
      localAddress = "192.168.100.15";
      agentContainer.homeConfig.programs.direnv.config.whitelist.prefix = [ "/home/agent/code" ];
    };
  } // lib.mapAttrs (_: mkClaw) {
    claws = "192.168.100.16";
    little-guy = "192.168.100.17";
  };
in
{
  imports = [ ../modules/dev-container.nix ];

  inherit devContainers;
}
