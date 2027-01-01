# Bring-Up Notes — RMX1811 LineageOS 16.0

## Upstream References Verified
| Component | Repo | Branch | Commit (HEAD) |
| :--- | :--- | :--- | :--- |
| Device Tree | `RMX1805/device_oppo_RMX1805` | `lineage-17.1` | `7a4379470d7a02cde53d0bfd13e750a853e8aa1f` |
| Vendor Blobs | `RMX1805/vendor_oppo` | `lineage-17.1` | `6b12b8639aff797230961d009449be6cf908de36` |
| TWRP Recovery | `TeamWin/android_device_realme_RMX1811` | `android-9.0` | `47fff8f3711512658ba4831761913ff6816b4270` |
| Kernel Source | `realme-kernel-opensource/realme_2_C1-AndroidP-kernel-source` | `master` | `b039a602c3e634b31e299efc80e5422f3181caa8` |

## Verified Hardware Partition Table (`fastboot getvar all`, serial `71b138e6`)
| Partition | Hex Size | Bytes | Matches `RMX1805/BoardConfig.mk`? |
| :--- | :--- | :--- | :--- |
| `system` | `0xd6900000` | `3599761408` | Exact match |
| `vendor` | `0x41f60000` | `1106640896` | Exact match |
| `userdata` | `0x2485f7e00` | `9804168704` | Exact match |
| `cache` | `0x10000000` | `268435456` | Exact match |
| `boot` | `0x4000000` | `67108864` | Exact match |
| `recovery` | `0x4000000` | `67108864` | Exact match |
| `dtbo` | `0x800000` | `8388608` | Yes (8 MiB) |
| `vbmeta` | `0x10000` | `65536` | Yes (64 KiB) |

- Bootloader status: `unlocked: yes`, `secure: yes`, `product: msm8953`, `variant: MTP eMMC`
- Initial battery voltage when connected: `3.48V` (`3478552 uV`) — charge before heavy flashing.

## Known Differences / Items to Check Once Recovery Is Booted
- **Android 10 -> 9 module diffs**: After the first GitHub Actions build attempt, check `build-tail.log` for any `lineage-17.1` module names in `device.mk` (such as `qti-telephony-hidl-wrapper`, `textclassifier.bundle1`, `ims-ext-common_system`) that may need adjusting or removal for `lineage-16.0`.
- **Prebuilt kernel & dtbo**: `device_oppo_RMX1805` uses `prebuilt/kernel` and `prebuilt/dtbo.img` (avoiding kernel compile time on CI).
- **SELinux**: Starts permissive (`androidboot.selinux=permissive` + `SELINUX_IGNORE_NEVERALLOWS := true`) for initial bring-up; tighten once booting cleanly.
