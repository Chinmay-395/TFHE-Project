# Hongyuan Liu FHE Research Environment

This repository is a local research setup for studying and experimenting with the Zama Fully Homomorphic Encryption stack on a CPU-only development machine.

The environment was created for Pop!\_OS 22.04 LTS / Ubuntu 22.04 and is intentionally isolated so that Python and Rust dependencies do not modify system-wide language installations.

The setup currently supports:

- Concrete-Python examples
- Concrete-ML examples
- TFHE-rs examples
- Local CPU execution
- Source-code reading for Zama Concrete, Concrete-ML, and TFHE-rs
- VS Code workspace-based development

This setup is CPU-first. The local machine used for this setup has Intel UHD Graphics and does not have an NVIDIA CUDA GPU, so the **host** install described below is CPU-only.

For GPU work, use the Docker image instead of the host install -- see
**[docs/DOCKER.md](docs/DOCKER.md)**.

---

## 0. GPU / Docker (any NVIDIA machine)

The host setup in the rest of this README installs into this specific laptop.
To run the same stack on a GPU node (CloudLab or otherwise), or to hand a
reproducible environment to someone else, use the container instead. The host
supplies only an NVIDIA driver; CUDA, Concrete-Python with GPU support,
Concrete-ML, Rust and tfhe-rs all come from the image.

```bash
sudo ./docker/host-setup.sh   # Docker + NVIDIA Container Toolkit
make build                    # ~10 min
make preflight                # what GPU / driver / compute capability is here
make bench-gpu                # the A-E sweep with GPU offload
```

`make help` lists everything. On a machine without an NVIDIA GPU the same
targets work and run CPU-only (`sudo ./docker/host-setup.sh --no-gpu` to
install just Docker).

On a CloudLab GPU node there is a host-preparation step first -- profiling
counters, clock stability and Docker's data-root all have to be set on the
host, because a container cannot set them. Run it once per instantiation:

```bash
sudo ./docker/cloudlab-prep.sh --apply   # then reboot if it says so
make cloudlab-check                      # must pass before any measurement run
make bench-measure                       # the sweep you quote numbers from
```

Full guide, including the compute-capability portability problem and the
compile-time / run-time debugging workflow: **[docs/DOCKER.md](docs/DOCKER.md)**.
CloudLab bring-up, access checklist and the container's measurement limits:
**[docs/CLOUDLAB.md](docs/CLOUDLAB.md)**.
Build rationale and current status: [docs/DOCKERIZATION-LOG.md](docs/DOCKERIZATION-LOG.md).

---

## 1. Machine used for this setup

The setup was verified on:

```text
OS: Pop!_OS 22.04 LTS
Base: Ubuntu 22.04 / jammy
Architecture: x86_64
CPU: Intel Core i5-8250U
CPU cores/threads: 8 logical CPUs
Memory: 24 GB
GPU: Mesa Intel UHD Graphics 620
Windowing system: Wayland
```

This environment should also work on a normal Ubuntu 22.04 LTS machine.

---

## 2. Project purpose

This project is intended as a reproducible local environment for understanding how Python-level FHE programs move through the Zama stack.

At a high level, the relevant stack is:

```text
Concrete-ML
    ↓
Concrete-Python
    ↓
Concrete Compiler
    ↓
TFHE / native execution
```

The local examples in this repository verify three basic things:

1. Concrete-Python can compile and run a small encrypted computation.
2. Concrete-ML can compile and simulate a small machine-learning model.
3. TFHE-rs can compile and run a small encrypted integer example.

---

## 3. Folder structure

The project root contains the following folders and files.

```text
hongyuan-liu-fhe/
├── repos/
├── examples/
├── scripts/
├── notes/
├── .venvs/
├── .toolchains/
├── .vscode/
├── env.sh
├── setup_all.sh
├── hongyuan-fhe.code-workspace
├── requirements.concrete.lock
├── requirements.concrete-ml.lock
├── rust-toolchain-used.txt
├── .gitignore
└── README.md
```

---

## 4. Folder and file explanation

### `repos/`

This folder contains cloned source repositories for reading, navigation, and future source-level exploration.

Expected contents:

```text
repos/
├── concrete/
├── concrete-ml/
└── tfhe-rs/
```

Purpose of each repo:

```text
repos/concrete
```

Zama Concrete compiler source repository. This is useful for studying the compiler/backend implementation and the lowering pipeline.

```text
repos/concrete-ml
```

Zama Concrete-ML source repository. This is useful for studying how machine-learning models are converted into Concrete-compatible circuits.

```text
repos/tfhe-rs
```

Zama TFHE-rs source repository. This is useful for studying the lower-level Rust implementation of TFHE primitives.

These repositories are not required for running the small examples, but they are useful for code reading and research.

---

### `examples/`

This folder contains runnable examples used to verify that the local setup works.

Expected contents:

```text
examples/
├── concrete-python/
├── concrete-ml/
└── tfhe-rs-demo/
```

#### `examples/concrete-python/`

Contains a small Concrete-Python example:

```text
examples/concrete-python/add_demo.py
```

This example compiles an encrypted addition function, generates keys, encrypts inputs, runs the encrypted computation, decrypts the result, and verifies that:

```text
2 + 6 = 8
```

Run it with:

```bash
source scripts/use_concrete.sh
python examples/concrete-python/add_demo.py
```

Expected success output:

```text
Concrete-Python demo OK
```

---

#### `examples/concrete-ml/`

Contains a small Concrete-ML example:

```text
examples/concrete-ml/logreg_simulate.py
```

This example trains a tiny logistic regression model, compiles it with Concrete-ML, and runs FHE simulation mode.

Run it with:

```bash
source scripts/use_concrete_ml.sh
python examples/concrete-ml/logreg_simulate.py
```

Expected success output:

```text
Concrete-ML simulation demo OK
```

---

#### `examples/tfhe-rs-demo/`

Contains a small Rust example using TFHE-rs.

Expected contents:

```text
examples/tfhe-rs-demo/
├── Cargo.toml
└── src/
    └── main.rs
```

This example encrypts two `u8` values, adds them homomorphically, decrypts the result, and verifies:

```text
5 + 3 = 8
```

Run it with:

```bash
source ./env.sh
cd examples/tfhe-rs-demo
cargo run --release
```

Expected success output:

```text
TFHE-rs demo OK
```

The first Rust build can take several minutes because dependencies are compiled. Later runs should be much faster.

---

### `scripts/`

This folder contains helper scripts.

Expected contents:

```text
scripts/
├── check_env.sh
├── use_concrete.sh
└── use_concrete_ml.sh
```

#### `scripts/check_env.sh`

Runs environment checks.

Fast check:

```bash
./scripts/check_env.sh
```

Full check:

```bash
./scripts/check_env.sh --full
```

The full check verifies:

- OS information
- CPU information
- required command-line tools
- Concrete-Python virtual environment
- Concrete-Python demo
- Concrete-ML virtual environment
- Concrete-ML demo
- local Rust toolchain
- TFHE-rs demo

Successful final output should include:

```text
Concrete-Python demo OK
Concrete-ML simulation demo OK
TFHE-rs demo OK
Environment check completed.
```

---

#### `scripts/use_concrete.sh`

Activates the Concrete-Python environment.

Use it with:

```bash
source scripts/use_concrete.sh
```

This activates:

```text
.venvs/concrete/
```

---

#### `scripts/use_concrete_ml.sh`

Activates the Concrete-ML environment.

Use it with:

```bash
source scripts/use_concrete_ml.sh
```

This activates:

```text
.venvs/concrete-ml/
```

---

### `notes/`

This folder is for project notes, research notes, setup notes, and future documentation.

It currently contains setup-oriented documentation generated during the environment creation process.

---

### `.venvs/`

This folder contains project-local Python virtual environments.

Expected contents:

```text
.venvs/
├── concrete/
└── concrete-ml/
```

#### `.venvs/concrete/`

Python virtual environment for Concrete-Python.

This environment is used for:

```bash
python examples/concrete-python/add_demo.py
```

#### `.venvs/concrete-ml/`

Python virtual environment for Concrete-ML.

This environment is used for:

```bash
python examples/concrete-ml/logreg_simulate.py
```

These virtual environments are intentionally stored inside the project so that system Python is not modified.

This folder should not be committed to Git.

---

### `.toolchains/`

This folder contains project-local Rust tooling.

Expected contents:

```text
.toolchains/
├── rustup/
└── cargo/
```

Purpose:

- Keep Rust local to this project.
- Avoid changing the global Rust installation.
- Allow this project to have its own Rust toolchain and Cargo package cache.

This folder should not be committed to Git.

---

### `.vscode/`

This folder is available for VS Code-specific settings if needed.

The main VS Code configuration is currently stored in:

```text
hongyuan-fhe.code-workspace
```

---

### `env.sh`

This file sets project-local environment variables.

Use it with:

```bash
source ./env.sh
```

It sets:

```text
FHE_ROOT
RUSTUP_HOME
CARGO_HOME
PATH
```

The important part is that Rust is redirected into the project:

```text
RUSTUP_HOME=.toolchains/rustup
CARGO_HOME=.toolchains/cargo
```

This prevents the project from modifying the user’s global Rust setup.

---

### `setup_all.sh`

This is the one-command setup script.

It performs the setup steps automatically:

1. Installs required Ubuntu/Pop!\_OS packages.
2. Creates the project-local Python environments.
3. Installs Concrete-Python.
4. Installs Concrete-ML.
5. Installs a project-local Rust toolchain.
6. Creates runnable examples.
7. Clones source repositories.
8. Creates helper scripts.
9. Creates the VS Code workspace file.
10. Runs a lightweight environment verification.

Run it from the project root:

```bash
./setup_all.sh
```

If the file is not executable:

```bash
chmod +x setup_all.sh
./setup_all.sh
```

---

### `hongyuan-fhe.code-workspace`

VS Code workspace file.

Open the project with:

```bash
code hongyuan-fhe.code-workspace
```

This opens the project with multiple folders visible in VS Code:

```text
root
concrete
concrete-ml
tfhe-rs
examples
notes
```

If the `code` command is unavailable, open VS Code manually and use:

```text
File → Open Workspace from File...
```

Then select:

```text
hongyuan-fhe.code-workspace
```

---

### `requirements.concrete.lock`

Dependency snapshot for the Concrete-Python virtual environment.

Generated from:

```bash
source .venvs/concrete/bin/activate
python -m pip freeze > requirements.concrete.lock
```

This file records the Python packages installed in the Concrete-Python environment.

---

### `requirements.concrete-ml.lock`

Dependency snapshot for the Concrete-ML virtual environment.

Generated from:

```bash
source .venvs/concrete-ml/bin/activate
python -m pip freeze > requirements.concrete-ml.lock
```

This file records the Python packages installed in the Concrete-ML environment.

---

### `rust-toolchain-used.txt`

Records the Rust and Cargo versions used during setup.

Example contents:

```text
rustc 1.95.0
cargo 1.95.0
```

The exact version may differ depending on when the setup script is run.

---

### `.gitignore`

Prevents generated environments and build artifacts from being committed.

Important ignored paths include:

```text
.venvs/
.toolchains/
.target/
**/target/
__pycache__/
.pytest_cache/
*.pyc
*.so
*.dylib
*.dll
*.egg-info/
.ipynb_checkpoints/
```

---

## 5. Fresh setup instructions

### Step 1: Create the project folder

```bash
mkdir -p ~/coding/research_work/Prof-Hongyuan-Liu/hongyuan-liu-fhe
cd ~/coding/research_work/Prof-Hongyuan-Liu/hongyuan-liu-fhe

mkdir -p repos examples scripts notes .venvs .toolchains .vscode
```

### Step 2: Add the setup script

Place `setup_all.sh` in the project root.

Then make it executable:

```bash
chmod +x setup_all.sh
```

### Step 3: Run setup

```bash
./setup_all.sh
```

The script may ask for the system password because it installs OS-level packages with `sudo apt`.

### Step 4: Run full verification

```bash
./scripts/check_env.sh --full
```

Expected successful output should include:

```text
Concrete-Python demo OK
Concrete-ML simulation demo OK
TFHE-rs demo OK
Environment check completed.
```

### Step 5: Open the VS Code workspace

```bash
code hongyuan-fhe.code-workspace
```

If the `code` command is unavailable, open VS Code manually:

```text
File → Open Workspace from File...
```

Then select:

```text
hongyuan-fhe.code-workspace
```

---

## 6. Daily usage

### Use Concrete-Python

From the project root:

```bash
source scripts/use_concrete.sh
python examples/concrete-python/add_demo.py
```

Expected output:

```text
2 + 6 = 8
Concrete-Python demo OK
```

---

### Use Concrete-ML

From the project root:

```bash
source scripts/use_concrete_ml.sh
python examples/concrete-ml/logreg_simulate.py
```

Expected output:

```text
Concrete-ML simulation demo OK
```

---

### Use TFHE-rs

From the project root:

```bash
source ./env.sh
cd examples/tfhe-rs-demo
cargo run --release
```

Expected output:

```text
5 + 3 = 8
TFHE-rs demo OK
```

---

## 7. Known warnings and what they mean

### `pkg_resources is deprecated`

During Concrete-Python import or execution, the following warning may appear:

```text
pkg_resources is deprecated as an API
```

This warning is currently harmless. Concrete-Python still imports and the demo still compiles and runs correctly.

If the output includes:

```text
Concrete-Python demo OK
```

then this warning can be ignored.

---

### `xgboost 1.6.2 is not supported on this platform`

During `pip check` in the Concrete-ML environment, this message may appear:

```text
xgboost 1.6.2 is not supported on this platform
```

This does not block the current Concrete-ML logistic regression example.

If the output includes:

```text
Concrete-ML import OK
Concrete-ML simulation demo OK
```

then the current Concrete-ML setup is usable.

This warning only matters if future work specifically requires XGBoost-based Concrete-ML models.

---

### `python: command not found`

On Pop!\_OS / Ubuntu, the global command may be:

```bash
python3
```

instead of:

```bash
python
```

Inside the virtual environments, `python` works normally.

Outside virtual environments, use:

```bash
python3
```

No global Python alias is required for this project.

---

## 8. CPU-only note

This local setup is intentionally CPU-only.

The machine used here has Intel UHD Graphics 620, not an NVIDIA CUDA GPU. Therefore, CUDA/GPU execution is not configured.

For GPU-specific TFHE/PBS acceleration experiments, use a separate machine with an NVIDIA CUDA-capable GPU.

Do not install CUDA-specific Concrete wheels on this local Intel GPU machine unless the hardware changes.

---

## 9. Verified result from current setup

A full verification run completed successfully with the following important outputs:

```text
Concrete-Python demo OK
Concrete-ML import OK
Concrete-ML simulation demo OK
TFHE-rs demo OK
Environment check completed.
```

This means the local environment is ready for CPU-based Concrete-Python, Concrete-ML simulation, and TFHE-rs experiments.

---

## 10. Suggested workflow for a professor or collaborator

After cloning or receiving this project folder:

1. Open a terminal at the project root.
2. Run:

```bash
./setup_all.sh
```

3. Verify:

```bash
./scripts/check_env.sh --full
```

4. Open in VS Code:

```bash
code hongyuan-fhe.code-workspace
```

5. Start with the examples:

```bash
source scripts/use_concrete.sh
python examples/concrete-python/add_demo.py
```

```bash
source scripts/use_concrete_ml.sh
python examples/concrete-ml/logreg_simulate.py
```

```bash
source ./env.sh
cd examples/tfhe-rs-demo
cargo run --release
```

Once these examples pass, the environment is ready for further research work.

---

## 11. Current setup status

The current project setup is complete and verified for:

```text
Concrete-Python: working
Concrete-ML simulation: working
TFHE-rs: working
VS Code workspace: created
Project-local Python environments: created
Project-local Rust toolchain: created
CPU-only execution: working
```
