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

# 3. Clean Android 10-only flags and packages from device.mk
DEVICE_MK="${DEVICE_DIR}/device.mk"
if [ -f "$DEVICE_MK" ]; then
  python3 - "$DEVICE_MK" <<'PY'
import re
import sys

path = sys.argv[1]
with open(path, 'r', encoding='utf-8') as f:
    text = f.read()

# Remove Zygote preforking (USAP pool) block
text = re.sub(
    r'# Zygote preforking\nPRODUCT_PROPERTY_OVERRIDES \+= \\\n(?:\s+persist\.device_config\.runtime_native\.usap_pool_[^\n]*\n)+\n?',
    '',
    text,
)

# Remove Q-only TextClassifier block
text = re.sub(
    r'# TextClassifier\nPRODUCT_PACKAGES \+= \\\n\s+textclassifier\.bundle1\n\n?',
    '',
    text,
)

# Remove Q-only QTI telephony/IMS XML wrapper entries and duplicate libdisplayconfig
drop_items = {
    'qti-telephony-hidl-wrapper',
    'qti_telephony_hidl_wrapper.xml',
    'qti-telephony-utils',
    'qti_telephony_utils.xml',
    'ims-ext-common.xml',
}

lines = text.splitlines(keepends=True)
seen = set()
out = []
for line in lines:
    stripped = line.strip()
    token = stripped.rstrip('\\').strip()
    if token in drop_items or 'android.hardware.telephony.ims.xml' in token:
        # Preserve continuation on previous line if this dropped line didn't end with '\'
        if not stripped.endswith('\\') and out and out[-1].rstrip().endswith('\\'):
            out[-1] = out[-1].rstrip()[:-1].rstrip() + '\n'
        continue
    if token == 'libdisplayconfig':
        if 'libdisplayconfig' in seen:
            continue
        seen.add('libdisplayconfig')
    out.append(line)

with open(path, 'w', encoding='utf-8') as f:
    f.writelines(out)
PY
fi

# 3b. Convert device/oppo/RMX1805/ims/Android.bp -> Android.mk
#     In LineageOS 16.0, ims-ext-common is defined in Make (vendor/codeaurora/telephony/ims/Android.mk),
#     so Soong cannot depend on it directly.
IMS_BP="${DEVICE_DIR}/ims/Android.bp"
IMS_MK="${DEVICE_DIR}/ims/Android.mk"
if [ -f "$IMS_BP" ]; then
  echo "==> Converting ${IMS_BP} to Pie Android.mk..."
  rm -f "$IMS_BP"
  cat > "$IMS_MK" <<'EOF'
LOCAL_PATH := $(call my-dir)

include $(CLEAR_VARS)
LOCAL_MODULE := ims-ext-common_system
LOCAL_MODULE_TAGS := optional
LOCAL_STATIC_JAVA_LIBRARIES := ims-ext-common
LOCAL_JAVA_LIBRARIES := ims-common
include $(BUILD_JAVA_LIBRARY)
EOF
fi

# 4. Convert Android 10+ vendor/oppo/RMX1805/Android.bp modules (android_app_import / dex_import)
#    to Android 9 Pie BUILD_PREBUILT rules in Android.mk, keeping soong_namespace {} in Android.bp.
VENDOR_DIR="${TREE_ROOT}/vendor/oppo/RMX1805"
VENDOR_BP="${VENDOR_DIR}/Android.bp"
VENDOR_MK="${VENDOR_DIR}/Android.mk"
if [ -f "$VENDOR_BP" ] && grep -qE 'android_app_import|dex_import' "$VENDOR_BP"; then
  echo "==> Converting ${VENDOR_BP} (android_app_import / dex_import) to Pie Android.mk..."
  python3 - "$VENDOR_BP" "$VENDOR_MK" <<'PY'
import re
import sys

bp_path, mk_path = sys.argv[1], sys.argv[2]
with open(bp_path, 'r', encoding='utf-8') as f:
    bp_text = f.read()

blocks = re.findall(r'(android_app_import|dex_import)\s*\{((?:[^{}]|\{[^{}]*\})*)\}', bp_text)
if not blocks:
    raise SystemExit("ERROR: Failed to parse any android_app_import/dex_import blocks")

def get_str(body, key):
    m = re.search(rf'\b{key}\s*:\s*"([^"]+)"', body)
    return m.group(1) if m else None

def get_bool(body, key):
    m = re.search(rf'\b{key}\s*:\s*(true|false)', body)
    return m.group(1) == "true" if m else False

entries = []
for kind, body in blocks:
    name = get_str(body, "name")
    owner = get_str(body, "owner") or "oppo"
    if kind == "android_app_import":
        apk = get_str(body, "apk")
        cert = get_str(body, "certificate") or "platform"
        privileged = get_bool(body, "privileged")
        dex_preopt_disabled = bool(re.search(r'dex_preopt\s*:\s*\{[^}]*enabled\s*:\s*false', body))
        lines = [
            "include $(CLEAR_VARS)",
            f"LOCAL_MODULE := {name}",
            f"LOCAL_MODULE_OWNER := {owner}",
            f"LOCAL_SRC_FILES := {apk}",
            f"LOCAL_CERTIFICATE := {cert}",
            "LOCAL_MODULE_TAGS := optional",
            "LOCAL_MODULE_CLASS := APPS",
            "LOCAL_MODULE_SUFFIX := $(COMMON_ANDROID_PACKAGE_SUFFIX)",
        ]
        if dex_preopt_disabled:
            lines.append("LOCAL_DEX_PREOPT := false")
        if privileged:
            lines.append("LOCAL_PRIVILEGED_MODULE := true")
        lines.append("include $(BUILD_PREBUILT)")
        entries.append("\n".join(lines))
    elif kind == "dex_import":
        m = re.search(r'jars\s*:\s*\[\s*"([^"]+)"\s*\]', body)
        jar = m.group(1) if m else None
        if not jar:
            raise SystemExit(f"ERROR: Could not parse jar for dex_import {name}")
        lines = [
            "include $(CLEAR_VARS)",
            f"LOCAL_MODULE := {name}",
            f"LOCAL_MODULE_OWNER := {owner}",
            f"LOCAL_SRC_FILES := {jar}",
            "LOCAL_MODULE_TAGS := optional",
            "LOCAL_MODULE_SUFFIX := $(COMMON_JAVA_PACKAGE_SUFFIX)",
            "LOCAL_MODULE_CLASS := JAVA_LIBRARIES",
            "include $(BUILD_PREBUILT)",
        ]
        entries.append("\n".join(lines))

mk_content = (
    "# Auto-generated by scripts/adapt-tree-pie.sh for LineageOS 16.0 (Android 9 Pie)\n"
    "LOCAL_PATH := $(call my-dir)\n\n"
    "ifeq ($(TARGET_DEVICE),RMX1805)\n\n"
    + "\n\n".join(entries)
    + "\n\nendif\n"
)

with open(mk_path, 'w', encoding='utf-8') as f:
    f.write(mk_content)

with open(bp_path, 'w', encoding='utf-8') as f:
    f.write("soong_namespace {\n}\n")

print(f"Converted {len(entries)} vendor modules to {mk_path}")
PY
fi

# 5. Verify prebuilt kernel & dtbo exist
echo "==> Checking prebuilt kernel artifacts:"
ls -lh "${DEVICE_DIR}/prebuilt/" || true

echo "==> Tree adaptation complete."
