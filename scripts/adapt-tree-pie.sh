#!/usr/bin/env bash
set -euo pipefail

TREE_ROOT="${1:-/mnt/los16}"
DEVICE_DIR="${TREE_ROOT}/device/oppo/RMX1805"

if [ ! -d "$DEVICE_DIR" ]; then
  echo "ERROR: Device directory not found: $DEVICE_DIR" >&2
  exit 1
fi

echo "==> Adapting ${DEVICE_DIR} for LineageOS 16.0 (Android 9 Pie)..."

# 1. Fix upstream BoardConfig.mk cmdline typo (missing space before androidboot.console)
BOARD_MK="${DEVICE_DIR}/BoardConfig.mk"
if [ -f "$BOARD_MK" ]; then
  sed -i 's/115200,n8androidboot\.console=/115200,n8 androidboot.console=/' "$BOARD_MK"
  # Ensure RMX1811 is always included in OTA assertions
  if ! grep -q "RMX1811" "$BOARD_MK"; then
    sed -i 's/TARGET_OTA_ASSERT_DEVICE := \(.*\)/TARGET_OTA_ASSERT_DEVICE := \1,RMX1811/' "$BOARD_MK"
  fi
  # On LineageOS 16.0 (Android 9 Pie), VNDK 28 is the current platform version;
  # prebuilts/vndk/v28 does not exist and PRODUCT_EXTRA_VNDK_VERSIONS fails dumpvars.
  sed -i '/^PRODUCT_EXTRA_VNDK_VERSIONS := 28$/d' "$BOARD_MK"
fi

# 2. Adjust lineage_RMX1805.mk for Android 9 Pie identity
LINEAGE_MK="${DEVICE_DIR}/lineage_RMX1805.mk"
if [ -f "$LINEAGE_MK" ]; then
  sed -i 's|^BUILD_FINGERPRINT := .*|BUILD_FINGERPRINT := "OPPO/RMX1811/RMX1811:9/PKQ1.190319.001/1605860022:user/release-keys"|' "$LINEAGE_MK"
  sed -i 's|^PRODUCT_MODEL := .*|PRODUCT_MODEL := RMX1811|' "$LINEAGE_MK"
fi

# 3. Clean Android 10-only flags from device.mk
DEVICE_MK="${DEVICE_DIR}/device.mk"
if [ -f "$DEVICE_MK" ]; then
  # Remove entire Zygote preforking (USAP pool) block and duplicate libdisplayconfig entry
  python3 - "$DEVICE_MK" <<'PY'
import re
import sys

path = sys.argv[1]
with open(path, 'r', encoding='utf-8') as f:
    text = f.read()

text = re.sub(
    r'# Zygote preforking\nPRODUCT_PROPERTY_OVERRIDES \+= \\\n(?:\s+persist\.device_config\.runtime_native\.usap_pool_[^\n]*\n)+\n?',
    '',
    text,
)

lines = text.splitlines(keepends=True)
seen = set()
out = []
for line in lines:
    stripped = line.strip()
    if stripped.startswith('libdisplayconfig'):
        if 'libdisplayconfig' in seen:
            continue
        seen.add('libdisplayconfig')
    out.append(line)
with open(path, 'w', encoding='utf-8') as f:
    f.writelines(out)
PY
fi

# 4. Verify prebuilt kernel & dtbo exist
echo "==> Checking prebuilt kernel artifacts:"
ls -lh "${DEVICE_DIR}/prebuilt/" || true

echo "==> Tree adaptation complete."
