{ pkgs, inputs, ... }:
{
  imports = [
    ./emacs.nix
    ./llms.nix
  ];

  programs.herdr.enable = true;

  home.packages = [
    # (llama-cpp.override { cudaSupport = true; })
    pkgs.grc
    pkgs.herdr-core
    pkgs.claude-code
    inputs.backlog-md.packages.x86_64-linux.default
  ];
}
