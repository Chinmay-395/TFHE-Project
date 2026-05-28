#!/usr/bin/env bash
source "$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/env.sh"
source "$FHE_ROOT/.venvs/concrete-ml/bin/activate"
echo "Using Concrete-ML environment"
python --version
