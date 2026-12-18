#!/usr/bin/env bash
# Build Strata's wave64 HIP engines for AMD gfx900 (Vega 10 / Radeon PRO WX 9100) on Linux.
#
# Uses AMD's TheRock gfx900 wheels (ROCm 7.14) in a local venv, no sudo, no system ROCm install.
# Builds: build-gfx900/strata, build-gfx900/src/inkling2/strata-inkling, build-q4lite-gfx900/strata-q4-lite.
# Run the binaries with LD_LIBRARY_PATH="$ROOT/lib:$LIBS" (or wrap them).
set -euo pipefail
cd "$(dirname "$0")/.."
ROOT_DIR=$PWD
VENV=${STRATA_GFX900_VENV:-$ROOT_DIR/.venv-rocm-gfx900}
ROCM_WHEEL=${STRATA_GFX900_ROCM:-7.14.0a20260612}

if [ ! -x "$VENV/bin/rocm-sdk" ]; then
  python3 -m venv "$VENV"
  "$VENV/bin/pip" install --index-url https://rocm.nightlies.amd.com/v2/gfx900/ \
    "rocm[libraries,devel]==$ROCM_WHEEL"
fi
ROCM=$("$VENV/bin/rocm-sdk" path --root)
LIBS=$(ls -d "$VENV"/lib/python3.*/site-packages/_rocm_sdk_libraries_gfx900/lib | head -1)
export ROCM_PATH="$ROCM" HIP_PLATFORM=amd HIP_COMPILER=clang HIP_RUNTIME=rocclr
export PATH="$ROCM/bin:$ROCM/llvm/bin:$PATH"
export LD_LIBRARY_PATH="$ROCM/lib:$LIBS:${LD_LIBRARY_PATH:-}"
COMMON=(
  -DCMAKE_BUILD_TYPE=Release -DSTRATA_BUILD_TESTS=OFF
  -DCMAKE_HIP_COMPILER="$ROCM/llvm/bin/clang++" -DCMAKE_HIP_COMPILER_ROCM_ROOT="$ROCM"
  -DCMAKE_C_COMPILER=/usr/bin/gcc -DCMAKE_CXX_COMPILER=/usr/bin/g++
  -DCMAKE_PREFIX_PATH="$ROCM;$LIBS"
  -DCMAKE_HIP_FLAGS="-isystem $ROCM/include --rocm-path=$ROCM --rocm-device-lib-path=$ROCM/amdgcn/bitcode"
)

cmake -S engine -B build-gfx900 "${COMMON[@]}" \
  -DSTRATA_HIP_GFX906=ON -DCMAKE_HIP_ARCHITECTURES=gfx900 -DSTRATA_PORTABLE=ON
cmake --build build-gfx900 --target strata strata-inkling -j"${JOBS:-4}"

cmake -S engine/src/q4lite -B build-q4lite-gfx900 "${COMMON[@]}" \
  -DQ4LITE_HIP=ON -DQ4LITE_HIP_ARCH=gfx900 -DQ4LITE_HIP_WAVE64=ON
cmake --build build-q4lite-gfx900 --target strata-q4-lite -j"${JOBS:-4}"

echo "Built:"
echo "  $ROOT_DIR/build-gfx900/strata"
echo "  $ROOT_DIR/build-gfx900/src/inkling2/strata-inkling"
echo "  $ROOT_DIR/build-q4lite-gfx900/strata-q4-lite"
echo "LD_LIBRARY_PATH=$ROCM/lib:$LIBS"
