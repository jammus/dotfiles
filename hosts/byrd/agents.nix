# byrd runs only the research agent.
{ pkgs, inputs, ... }:

let
  mkAgent = import ../../modules/mk-agent.nix { inherit pkgs inputs; };
in
{
  imports = [
    ../../modules/dev-container.nix

    (mkAgent {
      name = "research";
      hostAddress = "192.168.102.1";
      localAddress = "192.168.102.13";
      groups = [ "agents" ];
      nameservers = [ "1.1.1.1" ];
    })
  ];
}
