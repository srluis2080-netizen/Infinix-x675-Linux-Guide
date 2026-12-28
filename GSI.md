# Project Treble / GSI Notes — Infinix Hot 11 2022 (X675 / UMS512 A/B)

> User-reported Treble notes for **Infinix Hot 11 2022 (`X675`)** (Unisoc Tiger T610 / `ums512`, A/B layout). Treat build-specific notes as empirical user reports pending broader community verification.

## Reference Builds Mentioned

* **LineageOS (`a64_bvN`, Android 12 / 19.x note):** `https://sourceforge.net/projects/andyyan-gsi/files/lineage-19.x/lineage-19.1-20250606-UNOFFICIAL-a64_bvN.img.gz/download`
* **crDroid (`arm64_bvN`, Android 12.1 / 8.13):** `https://sourceforge.net/projects/gsi-projects/files/A12.1/crDroid-8.10/v-8.13/21012023/crDroid-8.13-arm64_bvN-Unofficial.img.xz/download`
* **phh-treble:** Used as architectural/Treble reference for `arm64` A/B behavior.

## Comparison Summary

| GSI / Base | Power & Doze | Wi-Fi + BT Coexistence | 3.5 mm Jack | Notes |
| :--- | :--- | :--- | :--- | :--- |
| LineageOS (19.x / `a64_bvN`) | High drain; no deep doze noted | Severe drop (\~10–15 Mbps down to \~700 kbps–1 Mbps with BT audio) | Dual output (headphones + speaker) | Needs re-test / vendor-side checks |
| crDroid (8.13 / `arm64_bvN`) | Deep doze achieved with **Enable handwave gesture** | No severe drop with Wi-Fi + BT enabled | Dual output (headphones + speaker) | Better baseline than LineageOS report |

## Pre-Customization Checklist (crDroid / Phh Treble)

Before theming or heavy setup:

1. Open **Settings → Phh Treble Settings → IMS features**.
2. **Required:** Enable **Request IMS network** (without it, mobile data failed to connect on the tested unit).
3. **Optional:** Enable **Force presence of 4G calling setting** only if your carrier/plan supports VoLTE; the author's unit is carrier-restricted/blocked for calls and does not rely on voice calls, so 4G calling is not marked mandatory here.
4. Open **Settings → Phh Treble Settings → Misc**.
5. **Required (Bluetooth):** Enable **Force-disable A2DP offload** (without it, Bluetooth headphones/devices failed to connect on the tested unit).
6. **Required:** **Reboot the device** so the IMS, Bluetooth, and Treble changes take effect.

## Recommended Developer Options

* **Wi-Fi scan throttling** (*limitación de búsqueda de Wi-Fi*): Recommended to reduce background scan overhead.
* **Disable absolute volume** (*inhabilitar volumen absoluto*): **Required** if your Bluetooth headphones lack independent/adjustable volume controls.
* **Tethering hardware acceleration** (*aceleración de hardware de conexión mediante dispositivo móvil*): **Optional** (unverified effect on this unit; leave as-is unless testing tethering behavior).

## Vendor-Level Caveats & AVB Notes

* **3.5 mm audio jack:** Simultaneous playback on headphones and speaker occurred on both GSIs, pointing to a **vendor** routing/HAL issue rather than a single GSI build.
* **AVB / `vbmeta`:** Avoid flashing a blank `vbmeta` (`--flag 3`) without accounting for the 14 chained descriptors; mismatched `vbmeta` causes bootloops.