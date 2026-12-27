cat > README.md << 'EOF'
# Infinix Hot 11 2022 (X675 / UMS512 A/B) — Linux Unbrick & Backup Toolkit

> **Native Linux guide and interactive toolkit** to recover from bootloops, dump stock A/B partitions, and manage bootloader operations on the **Infinix Hot 11 2022 (`X675`)** powered by the **Unisoc `ums512` (T700)** SoC — without Windows or 4GB+ stock `.pac` ROMs.

---

##  Why Most Guides Fail on the X675 (`0x00b9` Error)

Most publicly available `.pac` firmware files for the Infinix Hot 11 2022 (such as `X675-U880BNAB` or `X675-V880BNAB`) belong to the **Non-AB** hardware revision. If your device is the **A/B partition variant** (Kernel `4.14.193` / `ums512`), loading FDL binaries from those `.pac` files triggers:

```text
FDL2: incompatible partition
unexpected response (0x00b9)
```

### The Solution
The **Infinix Hot 12 Play NFC (`ums512`)** shares the exact same SoC, BROM exploit address (`0x3ee8`), and GPT A/B partition layout. Combining its FDL loaders with **TomKing062's `spreadtrum_flash` fork** grants full read/write access to all 77 GPT partitions natively on Linux.

---

##  Prerequisites

- **Linux OS** (Arch, Debian, Ubuntu, Fedora, etc.) with `git`, `make`, `gcc`, `unzip`, and `android-tools`.
- **TomKing062's `spreadtrum_flash` fork** (`https://github.com/TomKing062/spreadtrum_flash`).
- **`ums512_infinix_hot_12_play_nfc.zip`** from TomKing062's `[CVE-2022-38694_unlock_bootloader releases]` (https://github.com/TomKing062/CVE-2022-38694_unlock_bootloader/releases). 

---

##  Quick Setup

```bash
git clone https://github.com/TomKing062/spreadtrum_flash src
make -C src
cp src/spd_dump .
rm -rf src

unzip -o /path/to/ums512_infinix_hot_12_play_nfc.zip fdl1-dl.bin fdl2-dl.bin custom_exec_no_verify_3ee8.bin
./x675-toolkit.sh
```

---

##  Technical Findings: AVB 2.0 & Kernel `4.14.193`

- **14 Chained Partitions in `vbmeta`:** The X675 `vbmeta` descriptor table chains 14 partitions (`boot`, `dtbo`, `socko`, `odmko`, `vbmeta_system`, `vbmeta_system_ext`, `vbmeta_vendor`, `vbmeta_product`, `l_modem`, `l_ldsp`, `l_gdsp`, `pm_sys`, `l_agdsp`, `l_cdsp`). Flashing a blank `vbmeta` (`--flag 3`) breaks modem/super verification and causes an immediate bootloop.
- **AVB Signing Keys:**
  - Root `vbmeta` key: standard AOSP `testkey_rsa4096.pem` (`SHA1: 2597c218aae470a130f61162feaae70afd97f011`).
  - `boot` & `dtbo` chained key: OEM key (`SHA1: ea410c1b46cdb2e40e526880ff383f083bd615d5`).
  - Stock `boot` partition size: `67108864` bytes (`64 MB`), `SHA256_RSA4096`, `Rollback Index: 0`.

---

##  Credits

- **TomKing062** — `CVE-2022-38694` BROM exploit (`custom_exec_no_verify_3ee8.bin`) and the enhanced `spreadtrum_flash` fork.
- **ilyakurdyukov** — Original open-source `spreadtrum_flash` (`spd_dump`) utility.
