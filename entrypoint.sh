#!/bin/bash
# Arranca el servidor Strata con el motor q4e.
# Q4E_PROFILE: profile-one.json (1 chat, por defecto) o profile.json (4 chats).
# PORT: puerto de escucha (8080).
set -euo pipefail

PROFILE="${Q4E_PROFILE:-/opt/strata/profile-one.json}"
PORT="${PORT:-8080}"
SLOTS="${Q4E_SLOTS:-}"

cd /opt/strata/v0.2.9

# Interleave de RAM entre los 2 sockets (mismo efecto que run.sh en el host)
NUMACTL=()
if [ "${SCREAM_NUMA:-1}" != 0 ] && [ -d /sys/devices/system/node/node1 ] && command -v numactl >/dev/null; then
  NUMACTL=(numactl --interleave=all)
fi

exec ${NUMACTL[@]+"${NUMACTL[@]}"} /opt/venv/bin/python serve/server.py \
  --engine strata \
  --config "$PROFILE" \
  --port "$PORT" \
  --host 0.0.0.0
