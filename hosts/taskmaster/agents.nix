# The agent fleet on taskmaster; byrd runs only the research agent.
{ pkgs, inputs, ... }:

let
  mkAgent = import ../../modules/mk-agent.nix { inherit pkgs inputs; };

  lightpanda = pkgs.callPackage ../../packages/lightpanda/package.nix { };

  # Outbound allow-list for containers that default deny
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

  clawPackages = [
    lightpanda
    pkgs.uv
  ];

  fleetAgent = args: mkAgent ({ groups = [ "agents" ]; } // args);

  mkClaw = name: localAddress: fleetAgent {
    inherit name localAddress;
    uid = 1049;
    autoStart = true;
    packages = clawPackages;
    extraHomeModules = [ ../../home/claws.nix ];
  };
in
{
  imports = [
    ../../modules/dev-container.nix

    (fleetAgent {
      name = "agent-host";
      localAddress = "192.168.100.11";
      enableFirewallFiltering = true;
      inherit allowedDomains allowedIps;
    })

    (fleetAgent {
      name = "research";
      localAddress = "192.168.100.13";
      nameservers = [ "1.1.1.1" ];
    })

    (fleetAgent {
      name = "pi";
      localAddress = "192.168.100.15";
      homeConfig.programs.direnv.config.whitelist.prefix = [ "/home/agent/code" ];
    })

    (mkClaw "claws" "192.168.100.16")
    (mkClaw "little-guy" "192.168.100.17")
  ];
}
