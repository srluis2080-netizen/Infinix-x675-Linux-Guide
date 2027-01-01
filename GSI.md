# Project Treble / GSI Notes — Infinix Hot 11 2022 (X675 / UMS512 A/B)

> User-reported Treble notes for **Infinix Hot 11 2022 (`X675`)** (Unisoc Tiger T610 / `ums512`, A/B layout). Treat build-specific notes as empirical user reports pending broader community verification.

## Reference Builds Mentioned

* **LineageOS (`arm64_bvN`, Android 12 / 19.x note):** `https://sourceforge.net/projects/andyyan-gsi/files/lineage-19.x/lineage-19.1-20250606-UNOFFICIAL-arm64_bvN.img.gz/download`
* **crDroid (`arm64_bvN`, Android 12.1 / 8.13):** `https://sourceforge.net/projects/gsi-projects/files/A12.1/crDroid-8.10/v-8.13/21012023/crDroid-8.13-arm64_bvN-Unofficial.img.xz/download`
* **phh-treble:** Used as architectural/Treble reference for `arm64` A/B behavior.

## Comparison Summary

| GSI / Base | Power & Doze | Wi-Fi + BT Coexistence | 3.5 mm Jack | Camera | Fingerprint | Notes |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| LineageOS (19.x / `arm64_bvN`) | High drain; no deep doze noted | Severe drop (\~10–15 Mbps down to \~700 kbps–1 Mbps with BT audio) | Dual output (headphones + speaker) | No noticeable quality loss vs. stock | Works correctly (rear sensor recognized despite GSI targeting rear-mounted layouts) | Needs re-test / vendor-side checks |
| crDroid (8.13 / `arm64_bvN`) | Deep doze achieved with **Enable handwave gesture** | No severe drop with Wi-Fi + BT enabled | Dual output (headphones + speaker) | No noticeable quality loss vs. stock | Works correctly (rear sensor recognized despite GSI targeting rear-mounted layouts) | Better baseline than LineageOS report |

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

## Open Questions / Unexplained Behavior

* **Wi-Fi + BT coexistence differs between GSIs on the same stock vendor partition.** Normally this kind of radio coexistence issue is governed by the manufacturer's Wi-Fi/BT firmware blob, so it would be expected to behave the same regardless of GSI. That LineageOS shows a severe throughput drop while crDroid does not suggests something in each ROM's connectivity stack (framework-level coexistence parameters, driver version bundled with the build) also plays a role, not just the vendor partition alone. Flagged here as an open question rather than a settled vendor bug — community input welcome.
* **Stock base is Android 11 / XOS 7.6, but both tested GSIs are Android 12.** The vendor partition appears to only partially align with what API 31+ GSIs expect, which may explain the shared 3.5 mm jack dual-output behavior across both builds. Worth testing an Android 11-based GSI as a control to confirm whether this is specific to the vendor's API 31+ HAL support rather than a GSI-side issue.
