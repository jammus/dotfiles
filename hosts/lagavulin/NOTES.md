# lagavulin — MacBook Pro 15" (2019), NixOS

`MacBookPro15,1`: i7-9750H (Coffee Lake Refresh), Radeon Pro 555X (Polaris 11),
Apple T2, 314M shared ESP, 251GB SSD, 16GB RAM. macOS 14.7.6 Sonoma kept on
the APFS partition, FileVault on.

Role: desk-bound x86 workstation. The M1 (`chuckd`) stays on macOS as the
portable daily driver — see the reasoning in the chat that produced this host.

## Layout

| Part | Size | FS | Mount |
|---|---|---|---|
| nvme0n1p1 | 314M | vfat | `/boot` (shared with macOS — do not delete) |
| nvme0n1p2 | 120G | APFS | macOS 14.7.6 Sonoma, untouched |
| nvme0n1p3 | 32G | exFAT | `/media/share` (the only macOS ↔ Linux bridge) |
| nvme0n1p4 | 16G | LUKS2 swap | optional, see Hibernation |
| nvme0n1p5 | ~82G | LUKS2 → btrfs | `/`, `/nix`, `/home`, `/persist` |

The APFS container has already been shrunk to 120G
(`sudo diskutil apfs resizeContainer disk1 120g`), leaving 130.7G unallocated.
`cfdisk /dev/nvme0n1` carves p3/p4/p5 out of that free space.

btrfs subvolumes: `@`, `@nix`, `@home`, `@persist` (same logical shape as
giant-head, minus ZFS).

Why not ZFS: the T2 module replaces `boot.kernelPackages` with a patched
kernel, so ZFS becomes an out-of-tree module compiled against a forked
kernel, and ZFS root rules out swap/hibernate. One disk, no redundancy — the
only thing we actually wanted was snapshots, which btrfs gives us in-tree.

## Pre-install (macOS side)

1. Full Time Machine backup. The T2 partition work is not reversible.
2. Shrink APFS to make room: already done —
   `sudo diskutil apfs resizeContainer disk1 120g`. Growing it back only
   works while the freed space is still unallocated, so do not let anything
   claim it before the Linux install.
3. Security: hold **Cmd+R** into Recovery → Utilities → Startup Security
   Utility → set secure boot to **No Security** and allow booting from
   external media. Without this the T2 firmware refuses to boot the
   installer at all.

   Note this does **not** disable FileVault — encryption is a separate
   setting and stays on. That is precisely why the exFAT partition above is
   mandatory: Linux cannot read an APFS volume that FileVault has sealed, so
   without it there is no way to move a single file between the two systems.
4. Follow <https://wiki.t2linux.org/guides/preinstall/> — it covers the
   partition creation and the boot-picker behaviour.

### Install media

5. **Use the T2 ISO, not upstream NixOS.** `t2linux/nixos-t2-iso` is built
   around a patched `linux-t2` kernel:
   <https://github.com/t2linux/nixos-t2-iso/releases/latest> — take
   `nixos-t2-iso-minimal.iso` (the GNOME variant is split into `.part` files).

   Verified at `v6.18.35`: `version.txt` reads `26.11.20260616.567a49d`, the
   kernel is `linux-t2-6.18.35`, the initrd carries `apple-bce.ko`, and
   `EFI/BOOT/BOOTX64.EFI` is present — that last one is the path Startup
   Manager looks for.

   Write it raw; no reformatting and no erasing first:

   ```bash
   diskutil list external                 # confirm the stick's identifier
   diskutil unmountDisk /dev/diskX
   sudo dd if=nixos-t2-iso-minimal.iso of=/dev/rdiskX bs=1m
   ```

6. **The ISO does not contain the Wi-Fi firmware.** It ships the *extractor*,
   not the blobs: unpacking the squashfs at v6.18.35 turns up no
   `brcmfmac4364` anywhere, only `get-apple-firmware`. Without staging, the
   live environment has no network and `nixos-install` cannot run.

   Of the five methods in the firmware guide, only one works here:

   - **Method 4** (read the firmware off the macOS partition) — impossible.
     `linux-apfs-rw` rejects encrypted volumes outright (`super.c:1515`,
     *"encrypted volumes are not supported"*) and this macOS volume is
     FileVault-sealed.
   - **Method 5** (download a macOS recovery image from Apple) — needs
     internet, which is the very thing we are trying to obtain.
   - **Method 1** (stage on the ESP from macOS, retrieve from Linux) — the
     only offline option. Use the official script; it renames the files the
     way `brcmfmac` actually requests them. A flat
     `brcmfmac4364-pcie.bin` rename is not sufficient.

7. Back up the ESP before anything writes to it — systemd-boot will overwrite
   `/EFI/BOOT/BOOTX64.EFI`:

   ```bash
   sudo diskutil mount disk0s1
   sudo cp -a /Volumes/EFI ~/Desktop/efi-backup-$(date +%F)
   ```

8. Stage the firmware (Method 1) and the repo, then unmount:

   ```bash
   curl -L -o ~/Downloads/firmware.sh https://wiki.t2linux.org/tools/firmware.sh
   bash ~/Downloads/firmware.sh          # choose Method 1

   mkdir -p /Volumes/EFI/lagavulin
   rsync -a --exclude=.git ~/dots/ /Volumes/EFI/lagavulin/
   cp /Volumes/EFI/lagavulin/flake-install.nix /Volumes/EFI/lagavulin/flake.nix
   sync
   sudo diskutil unmount disk0s1
   ```

   The staged copy is ~2.0M, which the 314M ESP absorbs without trouble.

### Why flake-install.nix exists

`nixos-install --flake` fetches **every** locked input, not just the ones the
host imports. `./flake.nix` declares three that are unreachable from a live
environment:

| Input | URL | From the live env |
|---|---|---|
| `paved-paths` | `git+http://taskmaster:3000/...` | unreachable |
| `media-extensions` | `git+ssh://gitea@forge.int.r12.sh:2222/...` | unreachable |
| `secrets` | `git+ssh://git@github.com/jammus/secrets.git` | no key |

Of those, only `paved-paths` is consumed by lagavulin's tree, and only for
one package in `home.packages`. `flake-install.nix` declares the public
subset and drops that package; every module and every option is otherwise
identical, so the installed system is the real system rather than a stopgap
to be replaced. It is only named `flake.nix` inside the ESP copy — the
repo's own `./flake.nix` is untouched.

## Install

### Live environment

```bash
sudo mkdir -p /lib/firmware/brcm
sudo get-apple-firmware     # -> "Retrieve the firmware from the EFI partition"
nmtui                       # join Wi-Fi, then verify with ping
lsblk                       # p1 ESP 314M, p2 APFS, ~130.7G free
```

### Partition and format

```bash
cfdisk /dev/nvme0n1         # free space only: p3 32G exFAT, p4 16G, p5 rest
mkfs.exfat -n SHARE /dev/nvme0n1p3

cryptsetup luksFormat /dev/nvme0n1p5
cryptsetup open /dev/nvme0n1p5 cryptroot
mkfs.btrfs -L nixos /dev/mapper/cryptroot

mount /dev/mapper/cryptroot /mnt
btrfs subvolume create /mnt/@{,nix,home,persist}
umount /mnt

O="-o compress=zstd:1,noatime"
mount $O,subvol=@        /dev/mapper/cryptroot /mnt
mkdir -p /mnt/{nix,home,persist,boot,media/share}
mount $O,subvol=@nix     /dev/mapper/cryptroot /mnt/nix
mount $O,subvol=@home    /dev/mapper/cryptroot /mnt/home
mount $O,subvol=@persist /dev/mapper/cryptroot /mnt/persist
mount /dev/nvme0n1p1 /mnt/boot         # existing ESP, do not reformat
```

`p4` stays inert until configured — `configuration.nix` has `swapDevices = []`.
Create it only if hibernate is ever wanted: the space is not recoverable once
APFS grows back.

### UUIDs

Exactly three placeholders in `hardware-configuration.nix`. Every btrfs mount
goes through `/dev/mapper/cryptroot` and needs no UUID of its own.

```bash
blkid /dev/nvme0n1p1 /dev/nvme0n1p3 /dev/nvme0n1p5
```

| Option | Device |
|---|---|
| `boot.initrd.luks.devices."cryptroot".device` | nvme0n1p5 |
| `fileSystems."/boot".device` | nvme0n1p1 |
| `fileSystems."/media/share".device` | nvme0n1p3 |

The file to edit is
`/mnt/boot/lagavulin/hosts/lagavulin/hardware-configuration.nix`.

`nixos-generate-config --root /mnt` is optional — the initrd module list in
this repo is hand-written and already correct — but running it once and
diffing is cheap insurance.

### Install

```bash
nixos-install --flake /mnt/boot/lagavulin#lagavulin
```

Expect a long wait over Wi-Fi. It also fetches a macOS recovery image for
`hardware.apple-t2.firmware`; if that build fails, comment the firmware block
out, install, then re-add it with `nixos-rebuild switch`.

### After first boot

```bash
# once on a network that can reach the forge
git clone <dots> ~/dots && cd ~/dots
sudo nixos-rebuild switch --flake .#lagavulin   # picks up paved-paths
```

## First boot checklist

- [ ] `df /boot` — a 314M ESP with macOS on it, and roughly 80-100M per
      systemd-boot generation. `configurationLimit` is 3, which is about all
      it holds. If builds start failing on /boot, drop it to 2 first.
- [ ] LUKS passphrase accepts typing — the internal keyboard is SPI, so
      `applespi`/`spi_pxa2xx_platform`/`intel_lpss_pci`/`applesmc` must be in
      the initrd (they are, in configuration.nix). Without them the machine
      cannot get past the passphrase prompt with no USB keyboard attached.
- [ ] `nix.gc` ran: `systemctl list-timers nix-gc.timer`. The store hygiene
      settings are the direct fix for what happened on the macOS side.
- [ ] Internal display up, backlight adjust works.
- [ ] Keyboard, trackpad (no force-touch/palm-rejection — expected on Linux).
- [ ] `tiny-dfr` running: `systemctl status tiny-dfr`, Touch Bar shows media
      keys.
- [ ] Wi-Fi + Bluetooth up; BT is glitchy when also on 2.4 GHz Wi-Fi.
- [ ] Audio out + mic (mic is quiet by design without DSP).
- [ ] Suspend/resume: `systemctl suspend`. Expect trouble; see below.
- [ ] External display over USB-C, then hot-plug, then suspend/resume docked.

## Known quirks

**amdgpu freeze on mode change.** The t2linux wiki lists crashes on
resolution changes and `DRI_PRIME` as partially-working. Symptom: freeze,
fans to max, sudden shutdown. Fix:

```bash
echo low | sudo tee /sys/bus/pci/drivers/amdgpu/0000:0?:00.0/power_dpm_force_performance_level
```

...as a udev rule in `configuration.nix` (the commented block explains why it
is not on by default: `low` clamps the dGPU and you would notice in games).
Switch to `high` before GPU-heavy work.

**External displays.** One display per USB-C port; there is no MST, so no
daisy-chaining and no two-monitors-off-one-hub. 4K60 per port is comfortable,
5K/6K needs DSC and has known flicker bugs. Internal panel on the iGPU plus
externals on the dGPU means Wayland (niri/Plasma) — avoid Xorg for multi-GPU.

**Thunderbolt.** Marked working, but docks are the flakiest part: booting
docked is fine, undock/suspend/monitor-power-cycle can wedge the DP path. If
devices misbehave, add `pcie_ports=native` to `boot.kernelParams`. Prefer
direct USB-C→DP cables over a dock.

**Battery mode (experiment, not default).** Idle is ~20W with the dGPU
primary; writing `OFF` via vgaswitcheroo drops it to ~9W, but it is a
boot-time choice, not a hot toggle, and it may cost external display output
on this model. To try it: set `hardware.apple-t2.enableIGPU = true` and add
the `amdgpu-off.service` from
<https://wiki.t2linux.org/guides/hybrid-graphics/>, then test with a monitor
attached before relying on it.

**Hibernation.** `zramSwap` only. If you want a real hibernate, create the
16G LUKS2 swap at p4 during the pre-install (you will not get another chance
once APFS is grown back), add it as `boot.initrd.luks.devices` +
`swapDevices` + `boot.resumeDevice`. Untested on T2 — measure before
depending on it.

**Shared ESP with macOS.** Never let anything format `/boot`. Apple's
`/EFI/BOOT/BOOTX64.EFI` may be reused by systemd-boot; keep a copy before the
first install if the boot picker stops showing macOS.

## Deliberately not here (vs giant-head)

No `common/gpu/nvidia.nix` (amdgpu), no ZFS/`hostId`, no `services.printing`,
no syncthing folders, no CIFS `/nas/media` mount, no agenix/secrets. Add
`agenix.nixosModules.default` + `secrets.nixosModules.secrets` to the flake
entry when this host needs real secrets — note the SSH host keys would then
want to live in `/persist/ssh` rather than the default.
