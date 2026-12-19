{ config, lib, pkgs, ... }:

with lib;

let
  cfg = config.devContainers;

  defaultAuthorizedKeys = (import ../common/public-keys.nix).authorizedKeys;

  devContainerOptions = {
    options = {
      hostAddress = mkOption {
        type = types.str;
        default = "192.168.100.10";
        description = "Host address for the container";
      };
      
      localAddress = mkOption {
        type = types.str;
        default = "192.168.100.11";
        description = "Local address for the container";
      };
      
      allowedDomains = mkOption {
        type = types.listOf types.str;
        default = [
          "nixos.org"
        ];
        description = "List of domains to allow through firewall (resolved to IPs at boot time)";
      };
      
      nameservers = mkOption {
        type = types.listOf types.str;
        default = [ ];
        description = ''
          Static DNS servers for the container. When empty, the host's
          /etc/resolv.conf is used.
        '';
      };

      blockedIps = mkOption {
        type = types.listOf types.str;
        default = [ ];
        example = [ "100.64.0.0/10" ];
        description = ''
          Destination IPs or CIDRs the container must never reach, enforced in
          its own OUTPUT chain (e.g. 100.64.0.0/10, which the host routes out
          tailscale0).
        '';
      };

      tun = mkOption {
        type = types.bool;
        default = false;
        description = ''
          Give the container /dev/net/tun (plus CAP_NET_ADMIN in its own network
          namespace). Only needed for in-container VPNs; nixpkgs hands it out by
          default to user-namespaced containers with a private network.
        '';
      };

      autoStart = mkOption {
        type = types.bool;
        default = false;
        description = "Whether to auto-start the container";
      };
      
      config = mkOption {
        type = types.attrs;
        default = {};
        description = "Additional configuration to merge into the container";
      };
      
      enableFirewallFiltering = mkOption {
        type = types.bool;
        default = false;
        description = "Enable firewall-based IP filtering for allowed domains";
      };
      
      allowedIps = mkOption {
        type = types.listOf types.str;
        default = [];
        description = "Additional IP addresses to allow (backup if DNS fails)";
      };

      user = mkOption {
        type = types.nullOr (types.submodule {
          options = {
            name = mkOption {
              type = types.str;
              description = "Account name created inside the container.";
            };

            uid = mkOption {
              type = types.int;
              description = "Fixed uid for the account.";
            };

            groups = mkOption {
              type = types.listOf types.str;
              default = [ ];
              description = "Supplementary groups; defaults to a group named after the account.";
            };

            description = mkOption {
              type = types.str;
              default = "";
              description = "GECOS field for the account.";
            };

            linger = mkOption {
              type = types.bool;
              default = false;
              description = ''
                Enable linger so user services (home-manager, etc.) start
                without an interactive login session.
              '';
            };

            shell = mkOption {
              type = types.nullOr types.package;
              default = null;
              description = "Login shell; defaults to bash.";
            };

            sshAuthorizedKeys = mkOption {
              type = types.listOf types.str;
              default = defaultAuthorizedKeys;
              description = "SSH keys allowed to log in as this account.";
            };
          };
        });
        default = null;
        description = "Primary login account for the container.";
      };

      bindMounts = mkOption {
        type = types.attrsOf (types.submodule {
          options = {
            hostPath = mkOption {
              type = types.nullOr types.str;
              default = null;
              description = "Path on the host to bind into the container.";
            };
            isReadOnly = mkOption {
              type = types.bool;
              default = false;
              description = "Mount the host path read-only inside the container.";
            };
            mountOptions = mkOption {
              type = types.str;
              default = "";
              example = "idmap";
              description = ''
                Extra comma-separated mount options, e.g. `idmap` to give a
                user-namespaced container the same numeric uids as the host.
                Mounts that set this are passed to nspawn as extra flags.
              '';
            };
          };
        });
        default = {};
        example = literalExpression ''
          {
            "/home/agent/shared" = {
              hostPath = "/srv/agent-shared";
              isReadOnly = false;
            };
          }
        '';
        description = ''
          Directories shared between host and container. The attribute name is
          the mount point inside the container, `hostPath` is the source on the
          host.
        '';
      };
    };
  };
  
  hasMountOptions = m: m.mountOptions != "";

  bindFlag = mountPoint: m:
    "${if m.isReadOnly then "--bind-ro" else "--bind"}="
    + optionalString (m.hostPath != null) "${m.hostPath}:"
    + "${mountPoint}:${m.mountOptions}";

  mkDevContainer = name: containerCfg:
  let
    plainMounts = filterAttrs (_: m: !hasMountOptions m) containerCfg.bindMounts;
    flaggedMounts = filterAttrs (_: hasMountOptions) containerCfg.bindMounts;
  in
  {
    autoStart = containerCfg.autoStart;
    privateNetwork = true;
    hostAddress = containerCfg.hostAddress;
    localAddress = containerCfg.localAddress;
    privateUsers = "pick";
    bindMounts = plainMounts;
    extraFlags = mapAttrsToList bindFlag flaggedMounts;
    config = { config, pkgs, lib, ... }: {
      imports = [
        ../common/base.nix
        containerCfg.config
      ];

      users = {
        mutableUsers = lib.mkDefault false;
        allowNoPasswordLogin = lib.mkDefault true;
      };

      users.users = mkIf (containerCfg.user != null) {
        ${containerCfg.user.name} = {
          inherit (containerCfg.user) uid description linger;
          isNormalUser = true;
          initialHashedPassword = "*";
          extraGroups =
            if containerCfg.user.groups == [ ] then [ containerCfg.user.name ] else containerCfg.user.groups;
          shell = if containerCfg.user.shell == null then pkgs.bash else containerCfg.user.shell;
          openssh.authorizedKeys.keys = containerCfg.user.sshAuthorizedKeys;
        };
      };

      services.openssh.enable = mkDefault true;

      # Explicit nameservers replace the host's resolv.conf entirely.
      networking.useHostResolvConf = mkIf (containerCfg.nameservers != [ ]) (mkForce false);
      networking.resolvconf.enable = mkIf (containerCfg.nameservers != [ ]) false;
      environment.etc = optionalAttrs (containerCfg.nameservers != [ ]) {
        "resolv.conf".text = concatMapStringsSep "\n" (ns: "nameserver ${ns}") containerCfg.nameservers;
      };

      networking.enableIPv6 = false;

      networking.firewall = mkMerge [
        (mkIf (containerCfg.blockedIps != [ ]) {
          enable = true;
          extraCommands = concatMapStringsSep "\n" (ip: "iptables -A OUTPUT -d ${ip} -j REJECT") containerCfg.blockedIps;
        })

        (mkIf containerCfg.enableFirewallFiltering {
          enable = true;
          allowedTCPPorts = [ 22 ];
          checkReversePath = "loose";

          extraCommands = ''
            # Allow local loopback traffic
            iptables -A OUTPUT -o lo -j ACCEPT

            # Allow static IPs (supports both individual IPs and CIDR ranges)
            ${lib.concatMapStringsSep "\n" (ip:
              "iptables -A OUTPUT -d ${ip} -j ACCEPT"
            ) containerCfg.allowedIps}
            iptables -A OUTPUT -j REJECT
          '';
        })
      ];

      systemd.timers.resolve-domains = mkIf containerCfg.enableFirewallFiltering {
        wantedBy = [ "timers.target" ];
        timerConfig = {
          OnBootSec = "30s";
          Unit = "resolve-domains.service";
        };
      };

      systemd.services.resolve-domains = mkIf containerCfg.enableFirewallFiltering {
        serviceConfig = {
          Type = "oneshot";
        };
        script = ''
          echo "Starting domain resolution..."
          echo "Nameservers: $(cat /etc/resolv.conf)"

          # Test DNS resolution first
          echo "Testing DNS resolution..."
          ${pkgs.dnsutils}/bin/dig +short +time=5 +tries=2 google.com || echo "DNS test failed"

          # Resolve domains and add iptables rules
          ${lib.concatMapStringsSep "\n" (domain: ''
            echo "Resolving ${domain}..."
            for ip in $(${pkgs.dnsutils}/bin/dig +short +time=5 +tries=2 ${domain}); do
              echo "Result: $ip"
              if [[ $ip =~ ^[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
                echo "Adding IP: $ip for ${domain}"
                ${pkgs.iptables}/bin/iptables -I OUTPUT -d $ip -j ACCEPT || echo "Failed to add rule for $ip"
              fi
            done
          '') containerCfg.allowedDomains}

          echo "Domain resolution completed"
          echo "Final iptables OUTPUT rules:"
          ${pkgs.iptables}/bin/iptables -L OUTPUT -n
        '';
      };

      system.stateVersion = "25.11";
    };
  };
in

{
  options = {
    devContainers = mkOption {
      type = types.attrsOf (types.submodule devContainerOptions);
      default = {};
      description = "Development containers configuration";
    };
  };

  config = {
    containers = mapAttrs mkDevContainer cfg;

    # nspawn-flag mounts are invisible to the containers module.
    systemd.services = mapAttrs' (name: containerCfg:
      nameValuePair "container@${name}" ({
        unitConfig.RequiresMountsFor = mapAttrsToList
          (_: m: if m.hostPath != null then m.hostPath else m.mountPoint)
          (filterAttrs (_: hasMountOptions) containerCfg.bindMounts);
      } // optionalAttrs (!containerCfg.tun) {
        # nixpkgs hands out /dev/net/tun to user-namespaced containers.
        serviceConfig.DeviceAllow = mkForce (
          map (d: "${d.node} ${d.modifier}") config.containers.${name}.allowedDevices
        );
      })) cfg;

    networking.firewall.trustedInterfaces = mapAttrsToList (name: _: "ve-${name}") cfg;
    networking.nat.internalInterfaces = mapAttrsToList (name: _: "ve-${name}") cfg;
  };
}
