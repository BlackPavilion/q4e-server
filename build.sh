#!/usr/bin/env bash
# build.sh: construye la imagen q4e-server:latest.
# Si faltan los artefactos en .build (q4e y strata-vision), ejecuta prepare.sh.
#
# Variables: Q4E_HOME, STRATA, WORK, CTX (contexto temporal), TAG.
set -euo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)
WORK=${WORK:-$HERE/.build}
Q4E_HOME=${Q4E_HOME:-$WORK/strata-scream-p100}
STRATA=${STRATA:-$WORK/Strata}
CTX=${CTX:-$HOME/.tmp/q4e-ctx}
TAG=${TAG:-q4e-server:latest}

if [ ! -x "$Q4E_HOME/engine-q4e/build/q4e" ] || [ ! -x "$STRATA/build-vision/bin/strata-vision" ] \
   || [ ! -f "$STRATA/requirements.txt" ]; then
  Q4E_HOME="$Q4E_HOME" STRATA="$STRATA" WORK="$WORK" CTX="$CTX" bash "$HERE/prepare.sh"
fi
[ -x "$Q4E_HOME/engine-q4e/build/q4e" ] || { echo "falta $Q4E_HOME/engine-q4e/build/q4e" >&2; exit 1; }
[ -x "$STRATA/build-vision/bin/strata-vision" ] || { echo "falta $STRATA/build-vision/bin/strata-vision" >&2; exit 1; }
[ -f "$STRATA/requirements.txt" ] || { echo "falta $STRATA/requirements.txt" >&2; exit 1; }

rm -rf "$CTX"
mkdir -p "$CTX/strata" "$CTX/engine-q4e/build" "$CTX/engine/data" "$CTX/profiles"

# Strata v0.2.9 sin .venv (el venv se recrea en la imagen con requirements.txt)
tar -C "$(dirname "$STRATA")" --exclude="$(basename "$STRATA")/.venv" -cf - "$(basename "$STRATA")" \
  | tar -C "$CTX/strata" --strip-components=1 -xf -

cp "$Q4E_HOME/engine-q4e/build/q4e"            "$CTX/engine-q4e/build/q4e"
cp "$Q4E_HOME/engine/data/draft_vocab_sl.bin"  "$CTX/engine/data/draft_vocab_sl.bin"
cp "$HERE"/profiles/*.json                     "$CTX/profiles/"
cp "$HERE/entrypoint.sh" "$HERE/Dockerfile" "$CTX/"
cp "$HERE/LICENSE" "$HERE/NOTICE.md" "$CTX/"
cp -r "$HERE/licenses" "$CTX/licenses"

trap 'rm -rf "$CTX"' EXIT
docker build -t "$TAG" "$CTX"
echo "imagen lista: $TAG"
