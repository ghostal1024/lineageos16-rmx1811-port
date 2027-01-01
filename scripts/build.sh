#!/usr/bin/env bash
set -euo pipefail

TREE_ROOT="${1:-/mnt/los16}"
LUNCH_TARGET="${LUNCH_TARGET:-lineage_RMX1805-userdebug}"
CLEAN_BUILD="${CLEAN_BUILD:-false}"
export CCACHE_DIR="${CCACHE_DIR:-/tmp/ccache}"
export USE_CCACHE=1
export CCACHE_EXEC="$(command -v ccache)"

# LineageOS 16.0 uses OpenJDK 8 and Python 2 where needed
if [ -d /usr/lib/jvm/java-8-openjdk-amd64 ]; then
  export JAVA_HOME=/usr/lib/jvm/java-8-openjdk-amd64
  export PATH="${JAVA_HOME}/bin:${PATH}"
fi

# Avoid Jack/Soong OOM on 16 GB GitHub runners
export ANDROID_JACK_VM_ARGS="-Dfile.encoding=UTF-8 -XX:+TieredCompilation -Xmx6G"

# Speed up bring-up builds and reduce disk footprint
export WITH_DEXPREOPT=false
export WITHOUT_CHECK_API=true

mkdir -p "$CCACHE_DIR"
ccache -M 10G || true

cd "$TREE_ROOT"

if [ "$CLEAN_BUILD" = "true" ] && [ -d out ]; then
  echo "==> Cleaning out/ directory..."
  rm -rf out
fi

echo "==> Sourcing build environment..."
set +u
source build/envsetup.sh
lunch "$LUNCH_TARGET"
set -u

echo "==> Starting build: mka bacon"
mka bacon -j"$(nproc --all)"

echo "==> Build finished!"
ccache -s || true
ls -lh "${TREE_ROOT}/out/target/product/RMX1805/"lineage-16.0-*.zip || true
