#!/usr/bin/env bash
set -Eeuo pipefail

PROJECT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$PROJECT_ROOT"

FULL_CHECK="${1:-}"

echo "== OS =="
lsb_release -a || true

echo
echo "== CPU =="
lscpu | grep -E 'Model name|Architecture|CPU\(s\)' || true

echo
echo "== Common tools =="
for tool in git curl cmake ninja clang lld jq tree; do
  printf "%-10s" "$tool"
  command -v "$tool" || true
done

echo
echo "== Concrete-Python environment =="
source .venvs/concrete/bin/activate
python --version
python -m pip check || {
  echo "pip check reported an issue. Continuing because Concrete-ML import/runtime tests are more important here."
}
python - <<'PY'
from concrete import fhe
print("Concrete-Python import OK")
PY

if [ "$FULL_CHECK" = "--full" ]; then
  python examples/concrete-python/add_demo.py
fi

deactivate

echo
echo "== Concrete-ML environment =="
source .venvs/concrete-ml/bin/activate
python --version
python -m pip check || {
  echo "pip check reported an issue. Continuing because Concrete-ML import/runtime tests are more important here."
}
python - <<'PY'
import concrete.ml
print("Concrete-ML import OK")
PY

if [ "$FULL_CHECK" = "--full" ]; then
  python examples/concrete-ml/logreg_simulate.py
fi

deactivate

echo
echo "== Rust environment =="
source ./env.sh >/dev/null
rustc --version
cargo --version

if [ "$FULL_CHECK" = "--full" ]; then
  cd examples/tfhe-rs-demo
  cargo run --release
fi

echo
echo "Environment check completed."
