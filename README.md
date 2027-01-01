# LineageOS 16.0 Port — Realme C1 (`RMX1811`)

Automated **GitHub Actions** build setup for porting **LineageOS 16.0 (Android 9 Pie)** to the **Realme C1 (`RMX1811`)** (unified with `RMX1805` / `RMX1809`, Snapdragon 450 / `msm8953`, kernel `4.9`).

## Repository Layout
- `.github/workflows/build-lineage16.yml` — GitHub Actions workflow (disk cleanup, 8 GB swap, shallow sync, tree adaptation, build, log artifacts, GitHub Release publishing).
- `local_manifests/rmx1811.xml` — Shallow repo manifest pulling `RMX1805/device_oppo_RMX1805`, `RMX1805/vendor_oppo`, and `LineageOS/android_device_qcom_sepolicy`.
- `scripts/adapt-tree-pie.sh` — Applies LineageOS 16.0 compatibility fixes to the `lineage-17.1` base device tree (fixes `BOARD_KERNEL_CMDLINE` typo, sets Pie fingerprint, removes Android 10-only flags).
- `scripts/build.sh` — Runs `lunch lineage_RMX1805-userdebug` and `mka bacon` with `ccache` and memory-safe flags for 16 GB runners.
- `scripts/check-device.sh` — Local helper to inspect USB/fastboot/ADB device status.
- `docs/BRINGUP_NOTES.md` — Upstream commits, known differences, and bring-up tracking.

## Triggering a Build
1. Push this repository to GitHub.
2. Open the **Actions** tab → **Build LineageOS 16.0 (RMX1811)** → **Run workflow**.
3. On success, download `lineage-16.0-*.zip` from the created **GitHub Release**.
4. On failure, download the `lineage16-rmx1811-logs-*` artifact and inspect `build-tail.log`.
