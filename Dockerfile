# q4e-server: motor q4e (Scream-P100) + servidor Strata v0.2.9 + strata-vision.
# La imagen lleva el motor, el servidor y el venv; los pesos GGUF (36 GB) se
# montan en /data (ro). Construir con ./build.sh (prepara prepare.sh el
# contexto de build con el binario, la vista de Strata y los perfiles).
#
# Debian trixie = glibc 2.41 y python 3.13.5; los binarios q4e/strata-vision
# requieren GLIBC <= 2.38.
FROM debian:trixie-slim

LABEL org.opencontainers.image.source="https://github.com/BlackPavilion/q4e-server" \
      org.opencontainers.image.description="q4e engine + Strata v0.2.9 + strata-vision for Qwen4-35B-A3B (2x Tesla P100)" \
      org.opencontainers.image.licenses="MIT"

ENV DEBIAN_FRONTEND=noninteractive \
    PYTHONUNBUFFERED=1

# libcudart12/libcublas12/libcublaslt12: dependencias dinámicas de
# strata-vision (llama.cpp compilado con CUDA 12.4; el motor q4e es estático
# y solo usa el driver libcuda que inyecta el runtime nvidia). numactl:
# interleave de RAM entre los 2 sockets (entrypoint.sh lo hace en el host).
# libcudart12/libcublas12/libcublaslt12 están en non-free (añadir non-free a
# los componentes de la imagen slim).
RUN sed -i 's/^Components: main$/Components: main contrib non-free non-free-firmware/' \
        /etc/apt/sources.list.d/debian.sources \
    && apt-get update && apt-get install -y --no-install-recommends \
        python3 python3-venv ca-certificates numactl libgomp1 \
        libcudart12 libcublas12 libcublaslt12 \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /opt/strata

# venv con las dependencias fijadas de Strata (requirements.txt, versiones pinned)
COPY strata/requirements.txt /opt/strata/v0.2.9/requirements.txt
RUN python3 -m venv /opt/venv \
    && /opt/venv/bin/pip install --no-cache-dir -r /opt/strata/v0.2.9/requirements.txt

# Servidor Strata v0.2.9 + strata-vision (sin .venv: se usa /opt/venv)
COPY strata/ /opt/strata/v0.2.9/

# Motor q4e y vocabulario de draft
COPY engine-q4e/build/q4e /opt/strata/engine-q4e/build/q4e
COPY engine/data/draft_vocab_sl.bin /opt/strata/engine/data/draft_vocab_sl.bin

# Perfiles con rutas de contenedor (/data = pesos montados, /logs = salida)
# profile*[-sc117]*.json: Unsloth original y variante abliterated SC117
COPY profiles/ /opt/strata/

# Licencias y avisos de terceros
COPY LICENSE NOTICE.md /opt/strata/
COPY licenses/ /opt/strata/licenses/

COPY entrypoint.sh /usr/local/bin/entrypoint.sh
RUN chmod +x /opt/strata/engine-q4e/build/q4e \
             /opt/strata/v0.2.9/build-vision/bin/strata-vision \
             /usr/local/bin/entrypoint.sh

EXPOSE 8080

ENTRYPOINT ["/usr/local/bin/entrypoint.sh"]
