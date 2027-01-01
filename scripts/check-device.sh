#!/usr/bin/env bash
set -euo pipefail

echo "=== USB Devices ==="
lsusb || true

echo "=== Fastboot Devices ==="
fastboot devices -l || true

if fastboot devices | grep -q .; then
  echo "=== fastboot getvar all ==="
  fastboot getvar all 2>&1 || true
fi

echo "=== ADB Devices ==="
adb devices -l || true
