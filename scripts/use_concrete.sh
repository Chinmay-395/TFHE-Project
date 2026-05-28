#!/usr/bin/env bash
source "$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/env.sh"
source "$FHE_ROOT/.venvs/concrete/bin/activate"
echo "Using Concrete-Python environment"
python --version
