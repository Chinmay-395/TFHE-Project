# Hongyuan Liu FHE Research Project

This repository contains learning notes, scripts, and experiments for understanding Zama Concrete, Concrete-Python, Concrete-ML, MLIR lowering, TFHE, and GPU PBS acceleration.

## Repository contents

- `scripts/` — setup and environment-check scripts
- `tracer-demo/` — Python tracing examples
- `zama-examples/` — Concrete-Python examples
- `tutorial/` or `docs/` — notes and tutorial material
- `requirements/` — dependency lists for separate environments

## What is intentionally not committed

Local virtual environments, Concrete-ML environments, compiled `.so` files, generated FHE keys, ciphertexts, parameter JSON files, logs, profiler outputs, and cache folders are excluded through `.gitignore`.

## Recreate environment

Concrete-Python:

```bash
python3 -m venv .venv-concrete
source .venv-concrete/bin/activate
python -m pip install --upgrade pip
python -m pip install -r requirements/concrete.txt
```
