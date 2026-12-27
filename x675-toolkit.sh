#!/usr/bin/env bash
set -e

if [[ ! -f "./spd_dump" || ! -f "./fdl1-dl.bin" || ! -f "./fdl2-dl.bin" || ! -f "./custom_exec_no_verify_3ee8.bin" ]]; then
    echo "[!] Missing required binaries in current directory:"
    echo "    - spd_dump (compiled from TomKing062/spreadtrum_flash)"
    echo "    - fdl1-dl.bin, fdl2-dl.bin, custom_exec_no_verify_3ee8.bin"
    exit 1
fi

echo "============================================================"
echo "  Infinix Hot 11 2022 (X675 / UMS512 A/B) - Linux Toolkit"
echo "============================================================"
echo "1) Full Partition Backup (boot_a, boot_b, vbmeta_b)"
echo "2) Unbrick / Recover from Bootloop (Clone boot_a -> boot_b)"
echo "3) Restart ModemManager"
echo "4) Exit"
echo "============================================================"
read -rp "Select an option [1-4]: " opt

case "$opt" in
    1)
        sudo systemctl stop ModemManager || true
        echo "[*] Power off device and connect holding VOLUME DOWN..."
        sudo ./spd_dump --wait 300 exec_addr 0x3ee8 fdl fdl1-dl.bin 0x5500 fdl fdl2-dl.bin 0x9efffe00 exec r boot_a r boot_b r vbmeta_b reset
        sudo systemctl start ModemManager || true
        echo "[+] Backup completed."
        ;;
    2)
        if [[ ! -f "./boot_a" || ! -f "./vbmeta_b" ]]; then
            echo "[!] Error: 'boot_a' and 'vbmeta_b' not found in this folder."
            exit 1
        fi
        sudo systemctl stop ModemManager || true
        echo "[*] Force power off (Power + Vol+ + Vol-), then connect holding VOLUME DOWN..."
        sudo ./spd_dump --wait 300 exec_addr 0x3ee8 fdl fdl1-dl.bin 0x5500 fdl fdl2-dl.bin 0x9efffe00 exec w boot_b boot_a w vbmeta_b vbmeta_b reset
        sudo systemctl start ModemManager || true
        echo "[+] Device restored and rebooting."
        ;;
    3)
        sudo systemctl start ModemManager
        echo "[+] ModemManager started."
        ;;
    *)
        echo "Exiting."
        ;;
esac
	
