#!/usr/bin/env bash
set -euo pipefail

REPO_SPD="https://github.com/TomKing062/spreadtrum_flash.git"
URL_UMS512="${URL_UMS512:-https://github.com/TomKing062/CVE-2022-38694_unlock_bootloader/releases/download/1.72/ums512_infinix_hot_12_play_nfc.zip}"
EXPECTED_UMS512_SHA256="9a75acd2fa143035721eaa3100"

EXEC_ADDR="${EXEC_ADDR:-0x3ee8}"
FDL1_ADDR="${FDL1_ADDR:-0x5500}"
EXEC_MEM_ADDR="${EXEC_MEM_ADDR:-0x9efffe00}"
STOCK_AVB_SHA1="ea410c1b46cdb2e40e526880ff383f083bd615d5"

WORK_DIR="$(pwd)"
BACKUP_ROOT="${WORK_DIR}/backups"
MM_WAS_ACTIVE=0

cleanup() {
    local exit_code=$?
    if [[ "$MM_WAS_ACTIVE" -eq 1 ]]; then
        sudo systemctl start ModemManager >/dev/null 2>&1 || true
    fi
    exit "$exit_code"
}
trap cleanup EXIT

stop_modem_manager() {
    if systemctl is-active --quiet ModemManager 2>/dev/null; then
        MM_WAS_ACTIVE=1
        echo "[*] Stopping ModemManager..."
        sudo systemctl stop ModemManager
    fi
}

print_brom_prompt() {
    echo "[*] Bootloop BROM sequence:"
    echo "    1) Hold POWER + VOLUME DOWN until the screen turns off."
    echo "    2) Release POWER while keeping VOLUME DOWN held."
    echo "    3) Connect the USB cable while still holding VOLUME DOWN."
}

require_cmds() {
    local cmd
    for cmd in "$@"; do
        command -v "$cmd" >/dev/null 2>&1 || {
            echo "[!] Missing required command: $cmd"
            exit 1
        }
    done
}

check_bins() {
    local required=(
        "${WORK_DIR}/spd_dump"
        "${WORK_DIR}/fdl1-dl.bin"
        "${WORK_DIR}/fdl2-dl.bin"
        "${WORK_DIR}/custom_exec_no_verify_3ee8.bin"
    )
    local missing=0
    local bin
    for bin in "${required[@]}"; do
        if [[ ! -f "$bin" ]]; then
            missing=1
            break
        fi
    done

    if [[ "$missing" -eq 1 ]]; then
        echo "[!] Missing required binaries (spd_dump & UMS512 FDL loaders)."
        read -rp "Download and compile them automatically now? [y/N]: " setup_ans
        [[ "$setup_ans" =~ ^[Yy]$ ]] || { echo "Aborted."; exit 1; }

        if [[ ! -f "${WORK_DIR}/spd_dump" ]]; then
            require_cmds git make
            echo "[*] Cloning & compiling TomKing062/spreadtrum_flash..."
            rm -rf /tmp/spd_src
            git clone --depth 1 "$REPO_SPD" /tmp/spd_src
            make -C /tmp/spd_src
            cp /tmp/spd_src/spd_dump "${WORK_DIR}/spd_dump"
            chmod +x "${WORK_DIR}/spd_dump"
            rm -rf /tmp/spd_src
        fi

        if [[ ! -f "${WORK_DIR}/fdl1-dl.bin" || ! -f "${WORK_DIR}/fdl2-dl.bin" || ! -f "${WORK_DIR}/custom_exec_no_verify_3ee8.bin" ]]; then
            require_cmds curl unzip sha256sum
            echo "[*] Downloading UMS512 FDL loaders & CVE-2022-38694 exploit..."
            curl -fL "$URL_UMS512" -o /tmp/ums512.zip

            local dl_hash
            dl_hash="$(sha256sum /tmp/ums512.zip | awk '{print $1}')"
            if [[ "$dl_hash" != "${EXPECTED_UMS512_SHA256}"* ]]; then
                echo "[!] SHA256 prefix mismatch on ums512.zip: $dl_hash"
                rm -f /tmp/ums512.zip
                exit 1
            fi

            unzip -o /tmp/ums512.zip fdl1-dl.bin fdl2-dl.bin custom_exec_no_verify_3ee8.bin -d "$WORK_DIR"
            rm -f /tmp/ums512.zip
        fi
        echo "[+] Setup complete!"
    fi
}

run_spd_dump() {
    local -a args=()
    if [[ -n "$EXEC_ADDR" ]]; then
        args+=(exec_addr "$EXEC_ADDR")
    fi
    args+=(fdl fdl1-dl.bin "$FDL1_ADDR" fdl fdl2-dl.bin "$EXEC_MEM_ADDR" exec "$@")
    sudo "${WORK_DIR}/spd_dump" --wait 300 "${args[@]}"
}

# 0 = OEM/limpio probable, 1 = root/mod detectado, 2 = no verificable
is_stock_image() {
    local img="$1"
    [[ -f "$img" ]] || return 2

    if grep -aqE "MAGISK|APatch|magiskinit|kernelsu" "$img" 2>/dev/null; then
        return 1
    fi

    if command -v avbtool >/dev/null 2>&1; then
        if avbtool info_image --image "$img" 2>/dev/null | grep -q "$STOCK_AVB_SHA1"; then
            return 0
        fi
    fi

    local magic
    magic="$(head -c 8 "$img" 2>/dev/null || true)"
    if [[ "$magic" == "ANDROID!" || "$magic" == "VNDRBOOT" ]]; then
        return 2
    fi
    return 2
}

choose_vbmeta() {
    local dir="$1"
    local vh_a="$2"
    local vh_b="$3"

    if [[ "$vh_a" == "$vh_b" ]]; then
        echo "${dir}/vbmeta_a"
        return 0
    fi

    echo "[!] Mismatch between vbmeta_a and vbmeta_b:" >&2
    echo "    1) vbmeta_a (${vh_a})" >&2
    echo "    2) vbmeta_b (${vh_b})" >&2
    if [[ -f "${WORK_DIR}/vbmeta_stock.img" ]]; then
        echo "    3) ${WORK_DIR}/vbmeta_stock.img" >&2
    fi
    read -rp "Select vbmeta source to flash [1/2/3/abort]: " v_ans
    case "$v_ans" in
        1) echo "${dir}/vbmeta_a" ;;
        2) echo "${dir}/vbmeta_b" ;;
        3)
            if [[ -f "${WORK_DIR}/vbmeta_stock.img" ]]; then
                echo "${WORK_DIR}/vbmeta_stock.img"
            else
                echo "Missing vbmeta_stock.img." >&2
                return 1
            fi
            ;;
        *)
            echo "Aborted." >&2
            return 1
            ;;
    esac
}

smart_heal() {
    require_cmds sha256sum
    local stamp dump_dir
    stamp="$(date +%Y%m%d_%H%M%S)"
    dump_dir="${BACKUP_ROOT}/${stamp}"
    mkdir -p "$dump_dir"

    stop_modem_manager
    print_brom_prompt
    (
        cd "$dump_dir"
        run_spd_dump r boot_a r boot_b r vbmeta_a r vbmeta_b reset
    )

    local hash_a hash_b vhash_a vhash_b
    hash_a="$(sha256sum "${dump_dir}/boot_a" | awk '{print $1}')"
    hash_b="$(sha256sum "${dump_dir}/boot_b" | awk '{print $1}')"
    vhash_a="$(sha256sum "${dump_dir}/vbmeta_a" | awk '{print $1}')"
    vhash_b="$(sha256sum "${dump_dir}/vbmeta_b" | awk '{print $1}')"

    echo "------------------------------------------------------------"
    echo "Backup dir:      ${dump_dir}"
    echo "boot_a SHA256:   ${hash_a}"
    echo "boot_b SHA256:   ${hash_b}"
    echo "vbmeta_a SHA256: ${vhash_a}"
    echo "vbmeta_b SHA256: ${vhash_b}"
    echo "------------------------------------------------------------"

    cp -f "${dump_dir}/boot_a" "${WORK_DIR}/boot_a"
    cp -f "${dump_dir}/boot_b" "${WORK_DIR}/boot_b"
    cp -f "${dump_dir}/vbmeta_a" "${WORK_DIR}/vbmeta_a"
    cp -f "${dump_dir}/vbmeta_b" "${WORK_DIR}/vbmeta_b"

    if [[ "$hash_a" == "$hash_b" && "$vhash_a" == "$vhash_b" ]]; then
        echo "[+] Both Slot A and Slot B are identical and intact! Backup saved in ${dump_dir}."
        return 0
    fi

    echo "[!] Mismatch detected between Slot A and Slot B! Identifying clean stock slot..."
    local clean_boot="" rc=0

    set +e
    is_stock_image "${dump_dir}/boot_a"
    rc=$?
    set -e
    if [[ "$rc" -eq 0 ]]; then
        clean_boot="${dump_dir}/boot_a"
        echo "[+] Stock OEM signature confirmed in: boot_a"
    elif [[ "$rc" -eq 1 ]]; then
        echo "[!] Root/mod signature detected in boot_a"
    fi

    if [[ -z "$clean_boot" ]]; then
        set +e
        is_stock_image "${dump_dir}/boot_b"
        rc=$?
        set -e
        if [[ "$rc" -eq 0 ]]; then
            clean_boot="${dump_dir}/boot_b"
            echo "[+] Stock OEM signature confirmed in: boot_b"
        elif [[ "$rc" -eq 1 ]]; then
            echo "[!] Root/mod signature detected in boot_b"
        fi
    fi

    if [[ -z "$clean_boot" ]]; then
        if [[ -f "${WORK_DIR}/boot.img" ]]; then
            clean_boot="${WORK_DIR}/boot.img"
            echo "[!] Neither slot verified as OEM; using local ${WORK_DIR}/boot.img."
        else
            echo "[!] WARNING: Neither boot_a nor boot_b could be verified as OEM stock."
            echo "    Inspect ${dump_dir} or place a clean stock boot.img in ${WORK_DIR}."
            return 1
        fi
    fi

    local clean_vbmeta
    clean_vbmeta="$(choose_vbmeta "$dump_dir" "$vhash_a" "$vhash_b")"

    read -rp "Restore clean '$clean_boot' & '$clean_vbmeta' onto BOTH slots (A & B) now? [y/N]: " heal_ans
    if [[ "$heal_ans" =~ ^[Yy]$ ]]; then
        print_brom_prompt
        run_spd_dump \
            w boot_a "$clean_boot" \
            w boot_b "$clean_boot" \
            w vbmeta_a "$clean_vbmeta" \
            w vbmeta_b "$clean_vbmeta" \
            reset
        echo "[+] Both slots restored to clean stock state and rebooting!"
    else
        echo "Flash skipped; backups remain in ${dump_dir}."
    fi
}

bootloader_unlock() {
    echo "[!] EXPERIMENTAL: Bootloader unlock is NOT automated by spd_dump 'unlock_bootloader'."
    echo "[!] Unlocking wipes userdata, may trigger bootloops, and requires a verified X675/ums512 flow."
    read -rp "Type BACKUP_FIRST to dump splloader/uboot/miscdata (or anything else to cancel): " mode_ans
    [[ "$mode_ans" == "BACKUP_FIRST" ]] || { echo "Cancelled."; return 0; }

    require_cmds sha256sum
    local stamp unlock_dir
    stamp="$(date +%Y%m%d_%H%M%S)"
    unlock_dir="${BACKUP_ROOT}/unlock_${stamp}"
    mkdir -p "$unlock_dir"

    stop_modem_manager
    print_brom_prompt
    (
        cd "$unlock_dir"
        run_spd_dump r splloader r uboot r miscdata reset
    )
    sha256sum "${unlock_dir}/"* > "${unlock_dir}/SHA256SUMS"
    echo "[+] Saved pre-unlock dumps in ${unlock_dir}."
    echo "[i] Next: verify TomKing062's CVE-2022-38694_unlock_bootloader release notes for your exact payload."
}



check_bins

echo "============================================================"
echo "  Infinix Hot 11 2022 (X675 / UMS512 A/B) - Smart Toolkit"
echo "============================================================"
echo "1) Smart Dump & Auto-Heal (Timestamped backup + SHA256)"
echo "2) Manual Unbrick from Local Backup (boot_a -> boot_b, vbmeta_a -> vbmeta_b)"
echo "3) Bootloader Unlock (Experimental)"
echo "4) Restart ModemManager"
echo "5) Exit"
echo "============================================================"
read -rp "Select an option [1-5]: " opt

case "$opt" in
    1)
        smart_heal
        ;;
    2)
        if [[ ! -f "${WORK_DIR}/boot_a" || ! -f "${WORK_DIR}/vbmeta_a" ]]; then
            echo "[!] Error: Local 'boot_a' and 'vbmeta_a' not found. Run Option 1 first."
            exit 1
        fi
        stop_modem_manager
        print_brom_prompt
        run_spd_dump w boot_b "${WORK_DIR}/boot_a" w vbmeta_b "${WORK_DIR}/vbmeta_a" reset
        echo "[+] Slot B updated from local Slot A backup."
        ;;
    3)
        bootloader_unlock
        ;;
    4)
        MM_WAS_ACTIVE=1
        ;;
    *)
        echo "Exiting."
        ;;
esac
