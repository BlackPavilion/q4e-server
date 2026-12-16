# q4e-server

Imagen Docker del servidor **q4e** (motor propio para Qwen4-35B-A3B en
2× Tesla P100, `stein3/strata-scream-p100`) con **Strata v0.2.9** (API
OpenAI/Anthropic) y **strata-vision** (visión en CPU).

- **API**: `http://127.0.0.1:8080/v1` (OpenAI) · `/v1/messages` (Anthropic) · `/health`
- **Rendimiento**: ~158–160 t/s en 2× P100 con el modelo UD-Q4_K_XL y MTP
- **Contexto**: hasta 786.432 posiciones (perfil oficial y SC117)
- **Imagen**: ~2,1 GB (`debian:trixie-slim`, Python 3.13, CUDA runtime 12.4, q4e, Strata, strata-vision)

Los pesos GGUF (36 GB) **no** van en la imagen: se montan desde el host en
`/data/models` y `/data/prep`.

## Imagen publicada

```bash
docker pull ghcr.io/blackpavilion/q4e-server:latest
```

## Uso con Docker Compose

Estructura de directorios esperada (o define `MODELS_DIR`, `SC117_DIR`, `PREP_DIR`, `LOGS_DIR`):

```text
models/                                    # Unsloth UD-Q4_K_XL oficial
  Qwen4-35B-A3B-UD-Q4_K_XL-00001-of-00002.gguf
  Qwen4-35B-A3B-UD-Q4_K_XL-00002-of-00002.gguf
  mmproj-F16.gguf
sc117/                                     # opcional, variante abliterated SC117
  mmproj-BF16.gguf
  UD-Q4_K_XL/
    Qwen4-35B-A3B-abliterated-UD-Q4_K_XL-00001-of-00002.gguf
    Qwen4-35B-A3B-abliterated-UD-Q4_K_XL-00002-of-00002.gguf
prep/
  tokenizer/                               # tokenizer extraído del GGUF
logs/
```

```bash
docker compose up -d
docker compose logs -f          # hasta "ready: http://127.0.0.1:8080/v1"
curl -s http://127.0.0.1:8080/health
```

### Perfiles

| Perfil (`Q4E_PROFILE`) | Modelo | Chats simultáneos |
|---|---|---|
| `/opt/strata/profile-one.json` (defecto) | Unsloth UD-Q4_K_XL oficial | 1 |
| `/opt/strata/profile.json` | Unsloth UD-Q4_K_XL oficial | 4 |
| `/opt/strata/profile-sc117-one.json` | SC117 abliterated UD-Q4_K_XL | 1 |
| `/opt/strata/profile-sc117.json` | SC117 abliterated UD-Q4_K_XL | 4 |

```bash
Q4E_PROFILE=/opt/strata/profile-sc117-one.json docker compose up -d
```

### Notas de ejecución

- Requiere las dos P100 libres (~15,8 GiB de VRAM cada una); no coexiste con
  otro motor que use toda la VRAM.
- `seccomp:unconfined` es necesario para `numactl --interleave=all`
  (`set_mempolicy`) entre los 2 sockets NUMA.
- La carga del modelo tarda ~12 min leyendo 36 GB de un NVMe (más desde HDD);
  el healthcheck tiene `start_period: 900s`.
- El motor retiene ~40 GB de RAM; se recomienda un equipo con ≥52 GB.
- Pesos y tokenizer: se obtienen con
  [`stein3/strata-scream-p100`](https://github.com/stein3/strata-scream-p100)
  (`setup.sh --model qwen4_35b`) o descargando el GGUF de
  [`unsloth/Qwen4-35B-A3B-GGUF`](https://huggingface.co/unsloth/Qwen4-35B-A3B-GGUF).
  La variante abliterated es
  [`SC117/Qwen4-35B-A3B-abliterated-UD-GGUF`](https://huggingface.co/SC117/Qwen4-35B-A3B-abliterated-UD-GGUF)
  (debe ser el tier `UD-Q4_K_XL`; q4e no soporta `IQ4_XS`).

## Construir la imagen desde fuentes

Requisitos: Docker, git, cmake ≥3.22, CUDA 12.x con `sm_60` (p. ej.
`CUDA=/usr/local/cuda-12.4`), `g++-13`, y ~4 GB de RAM libres para compilar.

```bash
bash prepare.sh    # clona commits fijados y compila q4e + strata-vision
bash build.sh      # construye q4e-server:latest
```

`prepare.sh` deja los artefactos en `.build/`. También se pueden usar árboles
ya compilados con `Q4E_HOME=... STRATA=... bash build.sh`.

Publicar en GHCR:

```bash
docker tag q4e-server:latest ghcr.io/blackpavilion/q4e-server:latest
docker push ghcr.io/blackpavilion/q4e-server:latest
```

## Contenido

| Fichero | Qué es |
|---|---|
| `Dockerfile` | Imagen Debian trixie + Python 3.13 + libs CUDA 12.4 + venv + Strata v0.2.9 + strata-vision + q4e |
| `build.sh` | Prepara el contexto (`~/.tmp/q4e-ctx`) y construye `q4e-server:latest` |
| `prepare.sh` | Clona y compila los prerequisitos en `.build/` |
| `entrypoint.sh` | `numactl --interleave=all` + `serve/server.py` |
| `profiles/` | Perfiles de Strata (1 o 4 chats; modelo oficial o SC117) |
| `patches/strata-v0.2.9-qwen4.patch` | Cambios de servidor para Qwen4 (familia, parser, effort, esperas q4e) |
| `docker-compose.yml` | Servicio de ejemplo con las variables de host |
| `licenses/`, `NOTICE.md` | Licencias y avisos de los componentes de terceros |

## Licencia

MIT (ver [LICENSE](LICENSE) y [NOTICE.md](NOTICE.md)). `q4e`, Strata y
llama.cpp son MIT de sus respectivos autores; los pesos del modelo tienen sus
propias licencias y no se distribuyen aquí.
