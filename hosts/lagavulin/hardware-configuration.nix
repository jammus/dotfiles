# Written by hand ahead of the install. Do NOT trust the UUIDs below — they
# are placeholders. On the target machine either:
#
#   1) run `nixos-generate-config --root /mnt` and merge the fileSystems /
#      initrd sections over this one, or
#   2) fill in the UUIDs from `blkid` after the LUKS + btrfs setup in NOTES.md.
#
# Expected layout (single disk, nvme0n1 = 251GB):
#
#   p1  314M   vfat   ESP, shared with macOS        -> /boot
#   p2  120G   APFS   macOS 14.7.6 Sonoma (kept)    -> untouched
#   p3   32G   exFAT  macOS<->Linux file bridge     -> /media/share
#   p4   16G   LUKS2  swap (optional, hibernate)    -> see NOTES.md
#   p5  ~82G   LUKS2  -> btrfs, subvolumes          -> /, /nix, /home, /persist
#
# The APFS container has already been shrunk to 120G, leaving 130.7G
# unallocated on disk0. cfdisk on /dev/nvme0n1 carves p3/p4/p5 out of it.
#
# p3 is not optional in practice: macOS FileVault is on, so Linux cannot read
# the APFS volume at all. exFAT is the only bridge between the two systems,
# and the opportunity to create it is gone once the install is done.
#
# Subvolumes: @ (root), @nix, @home, @persist — same logical shape as
# giant-head, minus ZFS.

{ config, lib, pkgs, modulesPath, ... }:

{
  imports = [
    (modulesPath + "/installer/scan/not-detected.nix")
  ];

  boot.initrd.availableKernelModules = [
    "nvme"
    "xhci_pci"
    "usb_storage"
    "sd_mod"
    "sdhci_pci"
    "usbhid" # external keyboard fallback if applespi ever misbehaves
  ];
  boot.initrd.kernelModules = [ ];
  boot.kernelModules = [ "kvm-intel" ];
  boot.extraModulePackages = [ ];

  # --- LUKS ---------------------------------------------------------------
  # Replace with the LUKS2 container UUID from `blkid /dev/nvme0n1p3`.
  boot.initrd.luks.devices."cryptroot".device =
    "/dev/disk/by-uuid/00000000-0000-0000-0000-000000000000";
  # Pass NVMe TRIM through the mapper. Without it the SSD never hears about
  # blocks btrfs has freed and write performance decays over time.
  boot.initrd.luks.devices."cryptroot".allowDiscards = true;

  # Run `cryptsetup luksDump` and put the *inner* LUKS2 header here so the
  # disk can only be unlocked with the right passphrase + header pair.
  # boot.initrd.luks.devices."cryptroot".crypttabExtraOpts = [ ];

  # --- btrfs subvolumes ---------------------------------------------------
  fileSystems."/" = {
    device = "/dev/mapper/cryptroot";
    fsType = "btrfs";
    options = [ "subvol=@" "compress=zstd:1" "noatime" ];
  };

  fileSystems."/nix" = {
    device = "/dev/mapper/cryptroot";
    fsType = "btrfs";
    options = [ "subvol=@nix" "compress=zstd:1" "noatime" ];
    neededForBoot = true;
  };

  fileSystems."/home" = {
    device = "/dev/mapper/cryptroot";
    fsType = "btrfs";
    options = [ "subvol=@home" "compress=zstd:1" "noatime" ];
  };

  fileSystems."/persist" = {
    device = "/dev/mapper/cryptroot";
    fsType = "btrfs";
    options = [ "subvol=@persist" "compress=zstd:1" "noatime" ];
    neededForBoot = true;
  };

  # --- ESP (shared with macOS) -------------------------------------------
  # 314M, not ours alone. systemd-boot lives here; macOS files must survive.
  fileSystems."/boot" = {
    device = "/dev/disk/by-uuid/0000-0000";
    fsType = "vfat";
    options = [ "fmask=0077" "dmask=0077" ];
  };

  # --- Shared exFAT partition --------------------------------------------
  # The only way to move files between macOS and Linux while FileVault seals
  # the APFS volume. gid 100 is `users` on NixOS. `nofail` keeps a missing or
  # dirty p3 from blocking multi-user.target.
  fileSystems."/media/share" = {
    device = "/dev/disk/by-uuid/0000-0000";
    fsType = "exfat";
    options = [ "uid=1000" "gid=100" "fmask=0133" "dmask=0022" "nofail" ];
  };

  # Swap: zramSwap is on in configuration.nix. A disk swap partition is a
  # separate decision — see the hibernation section of NOTES.md.
  swapDevices = [ ];

  # exfat is not in the default set; without this nothing puts the module in
  # the initrd and the share is unavailable early.
  boot.supportedFilesystems = [ "exfat" ];

  networking.useDHCP = lib.mkDefault true;

  nixpkgs.hostPlatform = lib.mkDefault "x86_64-linux";
  hardware.cpu.intel.updateMicrocode =
    lib.mkDefault config.hardware.enableRedistributableFirmware;
}
