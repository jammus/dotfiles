{ pkgs, inputs, ... }:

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

  agentPackages = [
    pkgs.claude-code
    inputs.backlog-md.packages.x86_64-linux.default
  ];
  clawPackages = [
    lightpanda
    pkgs.uv
  ];

  mkAgent =
    {
      localAddress,
      uid ? 1047,
      autoStart ? false,
      # Do not inherit the host's resolv.conf: nixos-containers copies it once at
      # container start, which for autoStart containers happens before the host
      # itself has a nameserver - leaving the container with no DNS at all.
      nameservers ? [
        "192.168.100.10"
        "192.168.88.1"
      ],
      packages ? agentPackages,
      extraHomeModules ? [ ],
      homeConfig ? { },
      extra ? { },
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
        agentContainer = {
          inherit
            packages
            extraHomeModules
            homeConfig;
        };
      };
    } // extra;

  mkClaw = localAddress: mkAgent {
    inherit localAddress;
    uid = 1049;
    autoStart = true;
    packages = clawPackages;
    extraHomeModules = [ ../home/claws.nix ];
  };

  devContainers = {
    agent-host = mkAgent {
      localAddress = "192.168.100.11";
      extra = {
        enableFirewallFiltering = true;
        inherit allowedDomains allowedIps;
      };
    };

    research = mkAgent {
      localAddress = "192.168.100.13";
      nameservers = [ "1.1.1.1" ];
    };

    pi = mkAgent {
      localAddress = "192.168.100.15";
      homeConfig.programs.direnv.config.whitelist.prefix = [ "/home/agent/code" ];
    };

    claws = mkClaw "192.168.100.16";
    little-guy = mkClaw "192.168.100.17";
  };
in
{
  imports = [ ../modules/dev-container.nix ];

  inherit devContainers;
}
