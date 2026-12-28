# Infinix Hot 11 2022 (X675 / UMS512 A/B) — Linux Unbrick & Backup Toolkit

> Native Linux guide and interactive Bash toolkit to dump stock A/B partitions, recover from `boot`/`vbmeta` bootloops, and prepare critical pre-unlock backups on the Infinix Hot 11 2022 (`X675`) powered by the Unisoc `ums512` (T700) SoC — without Windows or 4GB+ stock `.pac` ROMs.

> Status: Experimental / Work in Progress. Compilation, automated asset download, menu flow, and `spd_dump` launch are verified on Linux (CachyOS). Physical BROM/FDL read/write cycles on the updated script remain pending full community confirmation. Always start with read-only backups.

---

## Scope & Current Limitations

To avoid misleading expectations, here is what `x675-toolkit.sh` currently covers and what it does not:

- Supported (Backup & Soft-Brick Recovery):
  - Timestamped dumps of `boot_a`, `boot_b`, `vbmeta_a`, and `vbmeta_b` under `backups/YYYYMMDD_HHMMSS/` with SHA256 comparison.
  - Guided slot restoration when a bootloop is caused by a patched `boot` or mismatched `vbmeta`.
  - Pre-unlock backup of `splloader`, `uboot`, and `miscdata` via Option 3 (`BACKUP_FIRST`).
- Not Supported:
  - Universal hard-brick recovery (does not touch `super`, `dtbo`, `init_boot`, or partition tables).
  - Automated bootloader unlocking (TomKing062's `spd_dump` fork does not expose a built-in `unlock_bootloader` subcommand; Option 3 is intentionally limited to safe pre-unlock backups).
  - Automatic `nvitem` calibration backups (back up critical calibration partitions manually if you plan to modify the bootloader).

---

## Why Most Guides Fail on the X675 (`0x00b9` Error)

Most publicly available `.pac` firmware files for the Infinix Hot 11 2022 (such as `X675-U880BNAB` or `X675-V880BNAB`) belong to the Non-AB hardware revision. If your device is the A/B partition variant (Kernel `4.14.193` / `ums512`), loading FDL binaries from those `.pac` files triggers:

```text
FDL2: incompatible partition
unexpected response (0x00b9)
```

### The Solution

The Infinix Hot 12 Play NFC (`ums512`) shares the same SoC, BROM exploit address (`0x3ee8`), and GPT A/B partition layout. Combining its FDL loaders with TomKing062's `spreadtrum_flash` fork allows read/write access to all 77 GPT partitions natively on Linux.

---

## Prerequisites

- Linux OS (Arch/CachyOS, Debian, Ubuntu, Fedora, etc.) with `git`, `make`, `gcc`, `curl`, `unzip`, and `sha256sum` (`avbtool` / `android-tools` optional for AVB signature checks).
- TomKing062's `spreadtrum_flash` fork: https://github.com/TomKing062/spreadtrum_flash
- UMS512 FDL loaders (`ums512_infinix_hot_12_play_nfc.zip`, release `1.72`): https://github.com/TomKing062/CVE-2022-38694_unlock_bootloader/releases/download/1.72/ums512_infinix_hot_12_play_nfc.zip

---

## Quick Setup

### Option A: Automatic Setup (Recommended)

Make the script executable and run it. It will prompt to clone/compile `spd_dump` and download/verify the UMS512 loaders:

```bash
chmod +x x675-toolkit.sh
./x675-toolkit.sh
```

### Option B: Manual Setup

```bash
git clone --depth 1 [https://github.com/TomKing062/spreadtrum_flash.git](https://github.com/TomKing062/spreadtrum_flash.git) src
make -C src
cp src/spd_dump .
rm -rf src

curl -fL "[https://github.com/TomKing062/CVE-2022-38694_unlock_bootloader/releases/download/1.72/ums512_infinix_hot_12_play_nfc.zip](https://github.com/TomKing062/CVE-2022-38694_unlock_bootloader/releases/download/1.72/ums512_infinix_hot_12_play_nfc.zip)" -o ums512.zip
unzip -o ums512.zip fdl1-dl.bin fdl2-dl.bin custom_exec_no_verify_3ee8.bin
./x675-toolkit.sh
```

---

## Entering BROM Mode (From Bootloop)

When the device is stuck in a bootloop, follow this exact sequence when `spd_dump` prints `Waiting for dl_diag connection (300s)`:

1. Hold POWER + VOLUME DOWN until the screen turns off completely.
2. Release POWER while keeping VOLUME DOWN held.
3. Connect the USB cable while still holding VOLUME DOWN.

---

## Toolkit Menu Overview

1. Smart Dump & Auto-Heal — Dumps `boot_a`, `boot_b`, `vbmeta_a`, and `vbmeta_b` into `backups/YYYYMMDD_HHMMSS/`, verifies SHA256 hashes, and optionally restores clean stock images to both slots (reply `N` to keep the session read-only).
2. Manual Unbrick from Local Backup — Flashes local `boot_a` -> `boot_b` and `vbmeta_a` -> `vbmeta_b` (requires both local files to exist first).
3. Bootloader Unlock (Experimental) — Requires typing `BACKUP_FIRST`. Safely dumps `splloader`, `uboot`, and `miscdata` into `backups/unlock_<timestamp>/` with a `SHA256SUMS` manifest before you attempt any manual unlock procedure.
4. Restart ModemManager — Manually starts `ModemManager` if needed (the script also automatically restores it on exit if it was active beforehand).
5. Exit

---

## Technical Findings: AVB 2.0 & Kernel `4.14.193`

- 14 Chained Partitions in `vbmeta`: The X675 `vbmeta` descriptor table chains 14 partitions (`boot`, `dtbo`, `socko`, `odmko`, `vbmeta_system`, `vbmeta_system_ext`, `vbmeta_vendor`, `vbmeta_product`, `l_modem`, `l_ldsp`, `l_gdsp`, `pm_sys`, `l_agdsp`, `l_cdsp`). Flashing a blank `vbmeta` (`--flag 3`) breaks modem/super verification and causes an immediate bootloop.
- AVB Signing Keys:
  - Root `vbmeta` key: standard AOSP `testkey_rsa4096.pem` (`SHA1: 2597c218aae470a130f61162feaae70afd97f011`).
  - `boot` & `dtbo` chained key: OEM key (`SHA1: ea410c1b46cdb2e40e526880ff383f083bd615d5`).
  - Stock `boot` partition size: `67108864` bytes (`64 MB`), `SHA256_RSA4096`, `Rollback Index: 0`.

---

## Disclaimer

Flashing low-level partitions on Unisoc devices carries a risk of data loss or hard-bricking. This toolkit is provided as-is for educational and recovery purposes. Never test flashing scripts on your only working device without verified external backups.

---

## Credits

- TomKing062 — `CVE-2022-38694` BROM exploit (`custom_exec_no_verify_3ee8.bin`) and the enhanced `spreadtrum_flash` fork.
- ilyakurdyukov — Original open-source `spreadtrum_flash` (`spd_dump`) utility.
