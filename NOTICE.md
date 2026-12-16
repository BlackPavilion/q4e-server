# Avisos de terceros

Los scripts, Dockerfile, perfiles y parches de este repositorio están bajo
licencia MIT (ver [LICENSE](LICENSE)).

La imagen `q4e-server` incluye o compila componentes de terceros con sus
propias licencias permisivas (todas incluidas en [`licenses/`](licenses/)):

- **q4e** (`engine-q4e/build/q4e`): motor propio del port `stein3/strata-scream-p100`
  (commit `01c053547fe8d7af7b216114807cbcf02f254492`), MIT — Copyright (c) 2026
  Niko1221 and the Strata contributors, Copyright (c) 2026 Megla123 (port a
  Tesla P100). Ver `licenses/strata-scream-p100-LICENSE.txt` y
  `licenses/strata-scream-p100-NOTICE.md`.
- **Strata v0.2.9** (`/opt/strata/v0.2.9`): servidor y herramientas de
  `Niko1221/Strata` (commit `c62d5e3a15b40ea51c96aae9e8d36928965f53ab`), MIT,
  con el parche local [`patches/strata-v0.2.9-qwen4.patch`](patches/strata-v0.2.9-qwen4.patch)
  (soporte Qwen4 / tool-calling / effort). Ver `licenses/Strata-v0.2.9-LICENSE.txt`.
- **strata-vision** (`build-vision/bin/strata-vision`): compilado contra
  `ggml-org/llama.cpp` (commit `3cf03257f219afbe7334045ff7c6a06ac68c627d`) y
  sFNX / Strata, MIT. Ver `licenses/llama.cpp-LICENSE.txt`.
- **Dependencias del sistema y de Python**: Debian trixie, numpy, jinja2,
  regex, pyyaml, tqdm, requests, pillow, psutil, etc. conservan sus licencias
  originales.

**No se distribuyen los pesos del modelo** (Qwen4-35B-A3B, ni el original de
Unsloth ni la variante abliterated SC117); se descargan aparte desde sus
repositorios y quedan bajo sus propias licencias.
