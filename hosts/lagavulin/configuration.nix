{ config, lib, pkgs, ... }:

{
  imports = [
    ./hardware-configuration.nix
    ../../common/base.nix
    ../../common/users.nix
    ../../common/networking.nix
    ../../common/bluetooth.nix
    ../../common/sound.nix
    ../../common/games.nix
  ];

  networking.hostName = "lagavulin";

  hardware.apple-t2.firmware = {
    enable = true;
    version = "sonoma";
  };

  hardware.facetimehd.enable = false;

  hardware.enableRedistributableFirmware = true;

  hardware.apple.touchBar = {
    enable = true;
    settings.MediaLayerDefault = true;
  };

  # hardware.apple-t2.enableIGPU = true;

  hardware.graphics = {
    enable = true;
    enable32Bit = true;
  };

  # The ESP is shared with macOS and is 314M, and systemd-boot keeps whole
  # kernels inside it (roughly 80-100M per generation). 3 is about the real
  # ceiling
  boot.loader.systemd-boot = {
    enable = true;
    editor = false;
    configurationLimit = 3;
  };

  boot.initrd.kernelModules = [
    "applespi"
    "spi_pxa2xx_platform"
    "intel_lpss_pci"
    "applesmc"
  ];
  boot.loader.efi.canTouchEfiVariables = true;
  boot.loader.efi.efiSysMountPoint = "/boot";

  zramSwap.enable = true;

  programs.niri = {
    enable = true;
    package = pkgs.niri;
  };
  services.xserver.xkb = {
    layout = "us";
    variant = "";
  };

  # Gamepads
  hardware.xone.enable = true;
  services.udev.extraRules = ''
    # DualShock 4 over Bluetooth
    KERNEL=="hidraw*", KERNELS=="*054C:05C4*", MODE="0666"
  '';

  virtualisation.libvirtd.enable = true;

  nix.settings.auto-optimise-store = true;
  nix.gc = {
    automatic = true;
    dates = "weekly";
    options = "--delete-older-than 14d";
  };

  system.stateVersion = "26.11";
}
