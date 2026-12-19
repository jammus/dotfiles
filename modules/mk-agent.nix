# Builds one agent container as a module, ready for a host's `imports`.
{ pkgs, inputs }:

let
  inherit (pkgs) lib;

  lan = import ../common/lan.nix;

  defaultPackages = [
    pkgs.claude-code
    inputs.backlog-md.packages.${pkgs.stdenv.hostPlatform.system}.default
  ];
in
{
  name,
  localAddress,

  hostAddress ? "192.168.100.10",
  # Must match the host user when `workspace` is idmapped.
  uid ? 1047,
  autoStart ? false,
  groups ? [ ],
  description ? "Agent",

  packages ? defaultPackages,
  extraHomeModules ? [ ],
  homeConfig ? { },

  nameservers ? [
    "192.168.100.10" # taskmaster's container bridge
    lan.gateway
  ],
  hosts ? {
    "192.168.100.10" = [
      "taskmaster"
      "forge.int.r12.sh"
    ];
  },
  # allow-list mode
  enableFirewallFiltering ? false,
  allowedDomains ? [ ],
  allowedIps ? [ ],
  # deny-list mode
  blockedIps ? [ ],

  # Host directory shared into the container, created for workspaceOwner.
  workspace ? null,
  workspaceMount ? "/home/agent/code",
  workspaceOwner ? "jammus",
  workspaceGroup ? "users",

  # cgroup limits for the container unit.
  memoryMax ? null,
  cpuQuota ? null,
  tasksMax ? null,

  # Escape hatch for container options not covered above.
  extra ? { },
}:
{
  systemd.tmpfiles.rules = lib.optionals (workspace != null) [
    "d ${builtins.dirOf workspace} 0755 ${workspaceOwner} ${workspaceGroup} -"
    "d ${workspace} 0755 ${workspaceOwner} ${workspaceGroup} -"
  ];

  systemd.services."container@${name}" = {
    preStart = lib.optionalString (workspace != null) ''
      install -d -o ${workspaceOwner} -g ${workspaceGroup} -m 0755 ${builtins.dirOf workspace} ${workspace}
    '';

    serviceConfig = lib.filterAttrs (_: v: v != null) {
      MemoryMax = memoryMax;
      CPUQuota = cpuQuota;
      TasksMax = tasksMax;
    };
  };

  devContainers.${name} = {
    inherit
      autoStart
      hostAddress
      localAddress
      nameservers
      enableFirewallFiltering
      allowedDomains
      allowedIps
      blockedIps
      ;

    bindMounts = lib.optionalAttrs (workspace != null) {
      ${workspaceMount} = {
        hostPath = workspace;
        mountOptions = "idmap";
      };
    };

    user = {
      name = "agent";
      inherit uid groups description;
      linger = true;
    };

    config = {
      imports = [ (import ./agent-container.nix { inherit inputs; }) ];

      agentContainer = {
        inherit
          packages
          hosts
          homeConfig
          ;

        extraHomeModules = lib.optionals (workspace != null) [
          { programs.direnv.config.whitelist.prefix = [ workspaceMount ]; }
        ] ++ extraHomeModules;
      };
    };
  } // extra;
}
