# MacBook Pro 15" (2019) — Intel i7-9750H + Radeon Pro 555X, Apple T2 chip.
# Model identifier MacBookPro15,1. 251GB SSD, 16GB RAM, macOS 14.7.6 Sonoma
# kept on the APFS partition (FileVault on).
#
# Desktop-role machine: stays docked, keeps macOS in a partition for the
# occasional Mac-only job, does the heavy x86 work.
#
# T2 support comes from nixos-hardware/apple-t2 + apple-macbook-pro, imported
# in flake.nix. Install steps, dual-boot, suspend and GPU quirks: ./NOTES.md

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
    # ../../common/desktop.nix is imported from flake.nix, same as giant-head.
  ];

  networking.hostName = "lagavulin";

  # --- Apple T2 ---------------------------------------------------------
  # Wi-Fi/Bluetooth firmware pulled from Apple recovery images at build time.
  # The blobs only ship inside specific macOS releases, and the enum here is
  # monterey|ventura|sonoma only — `sonoma` is both the newest supported
  # variant and the release actually installed alongside this system.
  hardware.apple-t2.firmware = {
    enable = true;
    version = "sonoma";
  };

  # The camera on T2 Macs is a plain UVC device hanging off the T2 USB bus
  # (uvcvideo picks it up), not the old Broadcom PCIe camera. Importing
  # nixos-hardware/apple turns the legacy facetimehd out-of-tree driver on by
  # default; it binds nothing on this hardware and pulls an unfree blob.
  hardware.facetimehd.enable = false;

  # Intel microcode updates are gated behind this flag, and nothing else in
  # this tree sets it — without it updateMicrocode in
  # hardware-configuration.nix silently evaluates to false.
  hardware.enableRedistributableFirmware = true;

  # Real Touch Bar buttons (media/brightness) rather than F-keys only.
  hardware.apple.touchBar = {
    enable = true;
    settings.MediaLayerDefault = true;
  };

  # The dGPU stays the primary display adapter. On this generation the
  # external outputs are typically routed to the Radeon, and that is the
  # configuration that modesets at boot. Flipping to iGPU-primary costs
  # external display support and is documented in NOTES.md as a battery
  # experiment, not the default.
  # hardware.apple-t2.enableIGPU = true;

  # --- Graphics ---------------------------------------------------------
  hardware.graphics = {
    enable = true;
    enable32Bit = true; # Steam / Proton
  };

  # --- Boot -------------------------------------------------------------
  # The ESP is shared with macOS and is 314M, and systemd-boot keeps whole
  # kernels inside it (roughly 80-100M per generation). 3 is about the real
  # ceiling; `df /boot` is checked in the first-boot checklist.
  boot.loader.systemd-boot = {
    enable = true;
    editor = false;
    configurationLimit = 3;
  };

  # Critical with a LUKS root. The internal keyboard on a T2 Mac is SPI, so
  # if these are not in the initrd there is no way to type the passphrase and
  # the machine will not reach stage 2 at all. Mirrors what
  # nixos-hardware/apple/macbook-pro/14-1 does, which has no 15-1 sibling.
  boot.initrd.kernelModules = [
    "applespi"
    "spi_pxa2xx_platform"
    "intel_lpss_pci"
    "applesmc"
  ];
  boot.loader.efi.canTouchEfiVariables = true;
  boot.loader.efi.efiSysMountPoint = "/boot";

  # --- Power / thermal --------------------------------------------------
  # Deliberately NOT thermald: it drives Intel DPTF, which Apple firmware
  # does not expose. Fan control comes from mbpfan (enabled by the
  # apple-macbook-pro profile in flake.nix) plus macsmc-hwmon, and TLP is
  # pulled in by common/pc/laptop.
  # services.thermald.enable = true;
  zramSwap.enable = true;

  # --- Desktop ----------------------------------------------------------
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

  # NOTE: if plugging in a monitor ever freezes the machine (fans to max,
  # sudden shutdown), that is the known amdgpu mode-change crash. The fix is
  # an udev rule pinning power_dpm_force_performance_level — see NOTES.md.
  # Left off by default because it clamps the dGPU and you would feel it in
  # games.

  virtualisation.libvirtd.enable = true;

  # --- Store hygiene ----------------------------------------------------
  # The macOS side of this machine reached 113GB across 50 darwin generations
  # because nothing ever collected, and auto-optimise-store was off the whole
  # time. base.nix already sets nix.optimise; this is the other half.
  nix.settings.auto-optimise-store = true;
  nix.gc = {
    automatic = true;
    dates = "weekly";
    options = "--delete-older-than 14d";
  };

  system.stateVersion = "26.11";
}
