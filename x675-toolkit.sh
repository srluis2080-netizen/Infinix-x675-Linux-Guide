#!/usr/bin/env bash
set -e

REPO_SPD="https://github.com"
URL_UMS512="https://github.com"

check_bins() {
    if [[ ! -f "./spd_dump" || ! -f "./fdl1-dl.bin" || ! -f "./fdl2-dl.bin" || ! -f "./custom_exec_no_verify_3ee8.bin" ]]; then
        echo "[!] Missing required binaries (spd_dump & UMS512 FDL loaders)."
        read -rp "Download and compile them automatically now? [y/N]: " setup_ans
        if [[ "$setup_ans" =~ ^[Yy]$ ]]; then
            echo "[*] Cloning & compiling TomKing062/spreadtrum_flash..."
            rm -rf /tmp/spd_src
            git clone --depth 1 "$REPO_SPD" /tmp/spd_src
            make -C /tmp/spd_src
            cp /tmp/spd_src/spd_dump .
            rm -rf /tmp/spd_src

            echo "[*] Downloading UMS512 FDL loaders & CVE-2022-38694 exploit..."
            curl -fL "$URL_UMS512" -o /tmp/ums512.zip
            unzip -o /tmp/ums512.zip fdl1-dl.bin fdl2-dl.bin custom_exec_no_verify_3ee8.bin
            rm -f /tmp/ums512.zip
            echo "[+] Setup complete!"
        else
            echo "Aborted."
            exit 1
        fi
    fi
}

is_stock_image() {
    local img="$1"
    # Verifica si contiene la firma OEM original de Infinix (SHA1: ea410c1b...) o sin rastros de Magisk/APatch
    if command -v avbtool >/dev/null 2>&1; then
        avbtool info_image --image "$img" 2>/dev/null | grep -q "ea410c1b46cdb2e40e526880ff383f083bd615d5" && return 0
    fi
    # Respaldo sin avbtool: busca cadenas de Magisk/APatch dentro del binario
    if grep -aqE "MAGISK|APatch|magiskinit" "$img" 2>/dev/null; then
        return 1
    fi
    return 0
}

smart_heal() {
    echo "[*] Stopping ModemManager..."
    sudo systemctl stop ModemManager || true
    echo "[*] Power off device (or hold Power + Vol+ + Vol-), then connect holding VOLUME DOWN..."
    sudo ./spd_dump --wait 300 exec_addr 0x3ee8 fdl fdl1-dl.bin 0x5500 fdl fdl2-dl.bin 0x9efffe00 exec r boot_a r boot_b r vbmeta_a r vbmeta_b reset

    HASH_A=$(sha256sum boot_a | awk '{print $1}')
    HASH_B=$(sha256sum boot_b | awk '{print $1}')
    VHASH_A=$(sha256sum vbmeta_a | awk '{print $1}')
    VHASH_B=$(sha256sum vbmeta_b | awk '{print $1}')

    echo "------------------------------------------------------------"
    echo "boot_a SHA256:   $HASH_A"
    echo "boot_b SHA256:   $HASH_B"
    echo "vbmeta_a SHA256: $VHASH_A"
    echo "vbmeta_b SHA256: $VHASH_B"
    echo "------------------------------------------------------------"

    if [[ "$HASH_A" == "$HASH_B" && "$VHASH_A" == "$VHASH_B" ]]; then
        echo "[+] Both Slot A and Slot B are identical and intact! Clean backup saved."
        sudo systemctl start ModemManager || true
        return 0
    fi

    echo "[!] Mismatch detected between Slot A and Slot B! Identifying clean stock slot..."
    CLEAN_BOOT=""
    CLEAN_VBMETA=""

    if is_stock_image "boot_a"; then
        CLEAN_BOOT="boot_a"
        echo "[+] Stock OEM signature confirmed in: boot_a"
    elif is_stock_image "boot_b"; then
        CLEAN_BOOT="boot_b"
        echo "[+] Stock OEM signature confirmed in: boot_b"
    else
        echo "[!] WARNING: Neither boot_a nor boot_b appears to be stock!"
        echo "    Please place a clean stock 'boot.img' for X675 in this folder and flash manually."
        sudo systemctl start ModemManager || true
        exit 1
    fi

    if [[ "$VHASH_A" != "$VHASH_B" ]]; then
        CLEAN_VBMETA="vbmeta_a"
    else
        CLEAN_VBMETA="vbmeta_b"
    fi

    read -rp "Restore clean '$CLEAN_BOOT' & '$CLEAN_VBMETA' onto BOTH slots (A & B) now? [y/N]: " heal_ans
    if [[ "$heal_ans" =~ ^[Yy]$ ]]; then
        echo "[*] Reconnect device holding VOLUME DOWN to flash clean stock images..."
        sudo ./spd_dump --wait 300 exec_addr 0x3ee8 fdl fdl1-dl.bin 0x5500 fdl fdl2-dl.bin 0x9efffe00 exec w boot_a "$CLEAN_BOOT" w boot_b "$CLEAN_BOOT" w vbmeta_a "$CLEAN_VBMETA" w vbmeta_b "$CLEAN_VBMETA" reset
        echo "[+] Both slots restored to clean stock state and rebooting!"
    fi

    sudo systemctl start ModemManager || true
}

check_bins

echo "============================================================"
echo "  Infinix Hot 11 2022 (X675 / UMS512 A/B) - Smart Toolkit"
echo "============================================================"
echo "1) Smart Dump & Auto-Heal (Checks Slot A vs Slot B SHA256)"
echo "2) Manual Unbrick from Local Backup (boot_a -> boot_b)"
echo "3) Restart ModemManager"
echo "4) Exit"
echo "============================================================"
read -rp "Select an option [1-4]: " opt

case "$opt" in
    1)
        smart_heal
        ;;
    2)
        if [[ ! -f "./boot_a" || ! -f "./vbmeta_b" ]]; then
            echo "[!] Error: Local 'boot_a' and 'vbmeta_b' not found. Run Option 1 first."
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
