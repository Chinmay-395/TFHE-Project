cat > setup_all.sh <<'BASH'
#!/usr/bin/env bash
set -Eeuo pipefail

trap 'echo ""; echo "Setup failed near line $LINENO. Check the message above."' ERR

PROJECT_ROOT="$(pwd)"
RUST_TOOLCHAIN="${RUST_TOOLCHAIN:-stable}"
TFHE_RS_VERSION="${TFHE_RS_VERSION:-1.6.1}"

echo "Project root: $PROJECT_ROOT"
echo "Rust toolchain: $RUST_TOOLCHAIN"
echo "TFHE-rs crate version: $TFHE_RS_VERSION"
echo

mkdir -p repos examples scripts notes .venvs .toolchains .vscode

echo "== 1. Installing OS-level build dependencies =="
sudo apt update
sudo apt install -y \
  build-essential \
  git \
  curl \
  ca-certificates \
  pkg-config \
  cmake \
  ninja-build \
  clang \
  lld \
  libssl-dev \
  libffi-dev \
  libomp-dev \
  python3.10 \
  python3.10-venv \
  python3-pip \
  jq \
  tree

echo
echo "== 2. Creating project-local environment file =="

cat > env.sh <<'EOF'
#!/usr/bin/env bash

export FHE_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# Rust stays local to this project
export RUSTUP_HOME="$FHE_ROOT/.toolchains/rustup"
export CARGO_HOME="$FHE_ROOT/.toolchains/cargo"

# Prefer project tools over global tools
export PATH="$CARGO_HOME/bin:$FHE_ROOT/.venvs/concrete/bin:$PATH"

echo "FHE project environment loaded:"
echo "  FHE_ROOT=$FHE_ROOT"
echo "  RUSTUP_HOME=$RUSTUP_HOME"
echo "  CARGO_HOME=$CARGO_HOME"
EOF

chmod +x env.sh
source ./env.sh

echo
echo "== 3. Creating Concrete-Python virtual environment =="

python3.10 -m venv .venvs/concrete
source .venvs/concrete/bin/activate
python -m pip install -U pip wheel setuptools
python -m pip install -U concrete-python
python -m pip freeze > requirements.concrete.lock
deactivate

echo
echo "== 4. Creating Concrete-ML virtual environment =="

python3.10 -m venv .venvs/concrete-ml
source .venvs/concrete-ml/bin/activate
python -m pip install -U pip wheel setuptools
python -m pip install -U concrete-ml
python -m pip freeze > requirements.concrete-ml.lock
deactivate

echo
echo "== 5. Installing project-local Rust toolchain =="

source ./env.sh >/dev/null

if ! command -v rustup >/dev/null 2>&1; then
  curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | \
    sh -s -- -y --no-modify-path --default-toolchain "$RUST_TOOLCHAIN"
else
  echo "Local rustup already found at: $(command -v rustup)"
fi

source ./env.sh >/dev/null

rustup default "$RUST_TOOLCHAIN"
rustup component add rustfmt clippy

rustc --version > rust-toolchain-used.txt
cargo --version >> rust-toolchain-used.txt

echo
echo "== 6. Creating Concrete-Python example =="

mkdir -p examples/concrete-python

cat > examples/concrete-python/add_demo.py <<'EOF'
from concrete import fhe


@fhe.compiler({"x": "encrypted", "y": "encrypted"})
def add(x, y):
    return x + y


inputset = [
    (0, 0),
    (1, 2),
    (2, 3),
    (4, 5),
    (7, 7),
]

print("Compiling Concrete-Python circuit...")
circuit = add.compile(inputset)

print("Generating keys...")
circuit.keygen()

print("Encrypting, running, and decrypting...")
enc_x, enc_y = circuit.encrypt(2, 6)
enc_result = circuit.run(enc_x, enc_y)
result = circuit.decrypt(enc_result)

print("2 + 6 =", result)
assert result == 8

print("Concrete-Python demo OK")
EOF

echo
echo "== 7. Creating Concrete-ML example =="

mkdir -p examples/concrete-ml

cat > examples/concrete-ml/logreg_simulate.py <<'EOF'
from sklearn.datasets import make_classification
from sklearn.model_selection import train_test_split
from concrete.ml.sklearn import LogisticRegression


X, y = make_classification(
    n_samples=60,
    n_features=8,
    n_informative=4,
    n_redundant=0,
    random_state=42,
)

X_train, X_test, y_train, y_test = train_test_split(
    X,
    y,
    test_size=0.2,
    random_state=42,
)

model = LogisticRegression(n_bits=4)
model.fit(X_train, y_train)

print("Compiling Concrete-ML model...")
model.compile(X_train)

clear_pred = model.predict(X_test)
sim_pred = model.predict(X_test, fhe="simulate")

print("Clear prediction:   ", clear_pred[:5])
print("FHE simulation pred:", sim_pred[:5])
print("Concrete-ML simulation demo OK")
EOF

echo
echo "== 8. Creating TFHE-rs demo project =="

mkdir -p examples/tfhe-rs-demo
cd examples/tfhe-rs-demo

if [ ! -f Cargo.toml ]; then
  cargo init --bin
fi

cat > Cargo.toml <<EOF
[package]
name = "tfhe-rs-demo"
version = "0.1.0"
edition = "2021"

[dependencies]
tfhe = { version = "$TFHE_RS_VERSION", features = ["boolean", "shortint", "integer"] }
EOF

cat > src/main.rs <<'EOF'
use tfhe::prelude::*;
use tfhe::{generate_keys, set_server_key, ConfigBuilder, FheUint8};

fn main() -> Result<(), Box<dyn std::error::Error>> {
    let config = ConfigBuilder::default().build();

    let (client_key, server_key) = generate_keys(config);
    set_server_key(server_key);

    let a = FheUint8::encrypt(5u8, &client_key);
    let b = FheUint8::encrypt(3u8, &client_key);

    let c = a + b;

    let result: u8 = c.decrypt(&client_key);
    println!("5 + 3 = {result}");

    assert_eq!(result, 8);
    println!("TFHE-rs demo OK");

    Ok(())
}
EOF

cd "$PROJECT_ROOT"

echo
echo "== 9. Cloning Zama source repositories for reading =="

clone_or_update() {
  local url="$1"
  local dir="$2"

  if [ -d "$dir/.git" ]; then
    echo "Updating existing repo: $dir"
    git -C "$dir" fetch --all --tags --prune || true
  elif [ -d "$dir" ] && [ "$(ls -A "$dir" 2>/dev/null)" ]; then
    echo "Directory exists and is not a git repo, skipping: $dir"
  else
    echo "Cloning: $url -> $dir"
    git clone --depth 1 "$url" "$dir"
    git -C "$dir" fetch --tags || true
  fi
}

clone_or_update "https://github.com/zama-ai/concrete.git" "repos/concrete"
clone_or_update "https://github.com/zama-ai/concrete-ml.git" "repos/concrete-ml"
clone_or_update "https://github.com/zama-ai/tfhe-rs.git" "repos/tfhe-rs"

if [ -d "repos/concrete/.git" ]; then
  echo "Initializing Concrete submodules. This may take a while."
  git -C repos/concrete submodule update --init --recursive --depth 1 || true
fi

echo
echo "== 10. Creating helper activation scripts =="

cat > scripts/use_concrete.sh <<'EOF'
#!/usr/bin/env bash
source "$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/env.sh"
source "$FHE_ROOT/.venvs/concrete/bin/activate"
echo "Using Concrete-Python environment"
python --version
EOF

cat > scripts/use_concrete_ml.sh <<'EOF'
#!/usr/bin/env bash
source "$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/env.sh"
source "$FHE_ROOT/.venvs/concrete-ml/bin/activate"
echo "Using Concrete-ML environment"
python --version
EOF

chmod +x scripts/use_concrete.sh scripts/use_concrete_ml.sh

echo
echo "== 11. Creating verification script =="

cat > scripts/check_env.sh <<'EOF'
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
python -m pip check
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
python -m pip check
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
EOF

chmod +x scripts/check_env.sh

echo
echo "== 12. Creating VS Code workspace =="

cat > hongyuan-fhe.code-workspace <<'EOF'
{
  "folders": [
    {
      "name": "root",
      "path": "."
    },
    {
      "name": "concrete",
      "path": "repos/concrete"
    },
    {
      "name": "concrete-ml",
      "path": "repos/concrete-ml"
    },
    {
      "name": "tfhe-rs",
      "path": "repos/tfhe-rs"
    },
    {
      "name": "examples",
      "path": "examples"
    },
    {
      "name": "notes",
      "path": "notes"
    }
  ],
  "settings": {
    "python.defaultInterpreterPath": "${workspaceFolder:root}/.venvs/concrete/bin/python",
    "python.terminal.activateEnvironment": true,

    "terminal.integrated.defaultProfile.linux": "bash",
    "terminal.integrated.env.linux": {
      "FHE_ROOT": "${workspaceFolder:root}",
      "RUSTUP_HOME": "${workspaceFolder:root}/.toolchains/rustup",
      "CARGO_HOME": "${workspaceFolder:root}/.toolchains/cargo",
      "PATH": "${workspaceFolder:root}/.toolchains/cargo/bin:${workspaceFolder:root}/.venvs/concrete/bin:${env:PATH}"
    },

    "rust-analyzer.cargo.targetDir": "${workspaceFolder:root}/.target/rust-analyzer",
    "rust-analyzer.check.command": "clippy",

    "files.exclude": {
      "**/__pycache__": true,
      "**/.pytest_cache": true,
      "**/target": true,
      "**/.venv": true
    }
  },
  "extensions": {
    "recommendations": [
      "ms-python.python",
      "ms-python.vscode-pylance",
      "ms-toolsai.jupyter",
      "rust-lang.rust-analyzer",
      "tamasfe.even-better-toml",
      "ms-vscode.cpptools",
      "ms-vscode.cmake-tools"
    ]
  }
}
EOF

echo
echo "== 13. Creating README and gitignore =="

cat > notes/README.md <<'EOF'
# Hongyuan Liu FHE Research Setup

This project is configured as a CPU-first local environment for studying:

- Zama Concrete-Python
- Zama Concrete-ML
- Zama Concrete Compiler source
- Zama TFHE-rs
- FHE / TFHE / PBS / GPU acceleration concepts

## Activate Concrete-Python

```bash
source scripts/use_concrete.sh