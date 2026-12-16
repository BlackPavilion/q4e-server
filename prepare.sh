#!/usr/bin/env bash
# prepare.sh: clona y compila en .build/ los prerequisitos de la imagen:
#   .build/strata-scream-p100  q4e (commit fijado)
#   .build/Strata             Strata v0.2.9 + patch Qwen4 + build-vision
#   .build/llama.cpp          commit fijado por Strata (solo cabeceras y vision)
#
# Requisitos: git, cmake >= 3.22, CUDA 12.x (sm_60; p. ej. CUDA=/usr/local/cuda-12.4),
# g++-13 (o HOSTCXX), ~4 GB de RAM libres para compilar q4e.
set -euo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)
WORK=${WORK:-$HERE/.build}
Q4E_HOME=${Q4E_HOME:-$WORK/strata-scream-p100}
STRATA=${STRATA:-$WORK/Strata}
GG=${GG:-$WORK/llama.cpp}
PATCH=$HERE/patches/strata-v0.2.9-qwen4.patch

Q4E_REPO=https://github.com/stein3/strata-scream-p100.git
Q4E_COMMIT=01c053547fe8d7af7b216114807cbcf02f254492
STRATA_REPO=https://github.com/Niko1221/Strata.git
STRATA_COMMIT=c62d5e3a15b40ea51c96aae9e8d36928965f53ab
LLAMA_REPO=https://github.com/ggml-org/llama.cpp.git
LLAMA_COMMIT=3cf03257f219afbe7334045ff7c6a06ac68c627d

say() { echo "prepare: $*"; }
die() { echo "prepare: $*" >&2; exit 1; }

if [ -z "${CUDA:-}" ]; then
  for d in /usr/local/cuda-12.4 /usr/local/cuda-12 /usr/local/cuda; do
    if [ -x "$d/bin/nvcc" ]; then export CUDA="$d"; break; fi
  done
fi
if [ -z "${HOSTCXX:-}" ]; then
  HOSTCXX=$(command -v g++-13 || command -v g++ || true)
  [ -n "$HOSTCXX" ] || die "no hay g++-13 ni g++ (define HOSTCXX)"
  export HOSTCXX
fi

fetch_repo() { # dir url commit
  local dir=$1 url=$2 commit=$3
  if [ ! -d "$dir/.git" ]; then
    say "clonando $url en $dir"
    mkdir -p "$dir"
    git -C "$dir" init -q
    git -C "$dir" remote add origin "$url" 2>/dev/null || git -C "$dir" remote set-url origin "$url"
  fi
  if ! git -C "$dir" cat-file -e "$commit^{commit}" 2>/dev/null; then
    say "descargando commit $commit"
    git -C "$dir" fetch -q --depth 1 origin "$commit"
  fi
  git -C "$dir" -c advice.detachedHead=false checkout -q --detach "$commit"
  [ "$(git -C "$dir" rev-parse HEAD)" = "$commit" ] || die "$dir no está en $commit"
}

# --- q4e (motor estático)
fetch_repo "$Q4E_HOME" "$Q4E_REPO" "$Q4E_COMMIT"
if [ ! -x "$Q4E_HOME/engine-q4e/build/q4e" ]; then
  say "compilando q4e (6-10 min)"
  (cd "$Q4E_HOME" && bash engine-q4e/build.sh)
fi

# --- Strata v0.2.9 + patch Qwen4 + strata-vision
fetch_repo "$STRATA" "$STRATA_REPO" "$STRATA_COMMIT"
if git -C "$STRATA" apply --reverse --check "$PATCH" 2>/dev/null; then
  say "patch Qwen4 ya aplicado en $STRATA"
elif git -C "$STRATA" apply --check "$PATCH"; then
  git -C "$STRATA" apply "$PATCH"
  say "patch Qwen4 aplicado en $STRATA"
else
  die "no se puede aplicar $PATCH a $STRATA (revisa cambios locales)"
fi

fetch_repo "$GG" "$LLAMA_REPO" "$LLAMA_COMMIT"

VISION=$STRATA/build-vision/bin/strata-vision
if [ ! -x "$VISION" ] || [ "$STRATA/tools/vision/gguf_meta.h" -nt "$VISION" ]; then
  # shellcheck source=/dev/null
  . "$Q4E_HOME/scripts/toolchain.sh"
  pick_toolchain
  HOSTCC=$(dirname "$HOSTCXX")/$(basename "$HOSTCXX" | sed 's/g++/gcc/')
  [ -x "$HOSTCC" ] || HOSTCC=$(command -v gcc || true)
  [ -n "$HOSTCC" ] || die "no hay gcc para compilar strata-vision"
  # En CPU sin AVX2, strata-vision se compila para esa CPU (STRATA_PORTABLE=OFF)
  native=()
  if ! grep -qw avx2 /proc/cpuinfo 2>/dev/null; then
    native=(-DSTRATA_PORTABLE=OFF)
  fi
  say "compilando strata-vision (nvcc $CUDA_VER, $HOSTCXX)"
  cmake -S "$STRATA/tools/vision" -B "$STRATA/build-vision" -DCMAKE_BUILD_TYPE=Release -DLLAMA_DIR="$GG" \
    -DSTRATA_VISION_CUDA=ON -DCMAKE_CUDA_ARCHITECTURES=60 -DCMAKE_CUDA_COMPILER="$NVCC" \
    -DCMAKE_CUDA_HOST_COMPILER="$HOSTCXX" -DCMAKE_C_COMPILER="$HOSTCC" -DCMAKE_CXX_COMPILER="$HOSTCXX" \
    ${native[@]+"${native[@]}"}
  cmake --build "$STRATA/build-vision" --target strata-vision -j "${JOBS:-6}"
fi
[ -x "$VISION" ] || die "la compilación no produjo $VISION"
say "listo: Q4E_HOME=$Q4E_HOME STRATA=$STRATA"
