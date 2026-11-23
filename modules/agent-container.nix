{ inputs }:
{ config, lib, pkgs, ... }:

let
  inherit (lib) mkDefault mkOption types;

  cfg = config.agentContainer;

  defaultHomeModules = [
    ../home/default.nix
    ../home/emacs.nix
    ../home/llms.nix
  ];

  defaultPackages = [
    pkgs.claude-code
    pkgs.bind
    pkgs.git
    pkgs.direnv
    pkgs.devenv
    pkgs.vim
    inputs.backlog-md.packages.x86_64-linux.default
  ];

  interactiveShellInit = ''
    if [[ $(${pkgs.procps}/bin/ps --no-header --pid=$PPID --format=comm) != "fish" && -z ''${BASH_EXECUTION_STRING} ]]
    then
      shopt -q login_shell && LOGIN_OPTION='--login' || LOGIN_OPTION=""
      exec ${pkgs.fish}/bin/fish $LOGIN_OPTION
    fi
  '';
in
{
  imports = [ inputs.home-manager.nixosModules.home-manager ];

  options.agentContainer = {
    user = mkOption {
      type = types.str;
      default = "agent";
      description = "Container account that receives the home-manager configuration.";
    };

    homeModules = mkOption {
      type = types.listOf types.unspecified;
      default = defaultHomeModules;
      description = "home-manager modules imported for the agent user.";
    };

    extraHomeModules = mkOption {
      type = types.listOf types.unspecified;
      default = [ ];
      description = "Additional home-manager modules for this container.";
    };

    homeConfig = mkOption {
      type = types.attrs;
      default = { };
      description = "Inline home-manager module merged into the agent user.";
    };

    basePackages = mkOption {
      type = types.listOf types.package;
      default = defaultPackages;
      description = "System packages present in every agent container.";
    };

    extraPackages = mkOption {
      type = types.listOf types.package;
      default = [ ];
      description = "Additional system packages for this container.";
    };

    hosts = mkOption {
      type = types.attrsOf (types.listOf types.str);
      default = {
        "192.168.100.10" = [
          "taskmaster"
          "forge.int.r12.sh"
        ];
      };
      description = "`networking.hosts` entries.";
    };
  };

  config = {
    home-manager = {
      useUserPackages = mkDefault true;
      extraSpecialArgs = { inherit inputs; };
      users.${cfg.user} = {
        imports = cfg.homeModules ++ cfg.extraHomeModules ++ [ cfg.homeConfig ];
      };
    };

    environment.systemPackages = cfg.basePackages ++ cfg.extraPackages;

    programs = {
      fish.enable = true;
      bash.interactiveShellInit = interactiveShellInit;
    };

    networking.hosts = cfg.hosts;
  };
}
