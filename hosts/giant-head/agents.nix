{ pkgs, inputs, ... }:

let
  mkAgent = import ../../modules/mk-agent.nix { inherit pkgs inputs; };

  lan = import ../../common/lan.nix;
  taskmaster = lan.hosts.taskmaster;
  pistachio = lan.hosts.pistachio;

  agentsRoot = "/home/jammus/agents";
in
{
  imports = [
    ../../modules/dev-container.nix

    (mkAgent {
      name = "pi";
      hostAddress = "192.168.101.1";
      localAddress = "192.168.101.15";
      # Matches jammus, since the workspace is idmapped.
      uid = 1000;

      nameservers = [
        taskmaster
        pistachio
      ];
      hosts = {
        ${taskmaster} = [ "taskmaster" ];
      };

      # No tailnet: the container has no identity of its own.
      blockedIps = [ "100.64.0.0/10" ];

      workspace = "${agentsRoot}/pi/code";

      memoryMax = "8G";
      cpuQuota = "400%";
      tasksMax = 4096;
    })
  ];

  systemd.tmpfiles.rules = [ "d ${agentsRoot} 0755 jammus users -" ];
}
