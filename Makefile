# Docker workflow for the FHE research environment.
#
#   make help
#
# Everything below works identically on a CPU-only laptop and on a GPU node;
# GPU flags are added only when a GPU is actually present.

SHELL := /bin/bash

IMAGE      ?= fhe-research
TAG        ?= latest
DOCKERFILE := docker/Dockerfile

# A container's CUDA runtime must not exceed what the host driver supports.
# `make preflight` tells you the ceiling on a given node.
CUDA_TAG   ?= 12.4.1
UBUNTU_TAG ?= ubuntu22.04

RUST_VERSION        ?= 1.95.0
CONCRETE_VERSION    ?= 2.11.0
CONCRETE_ML_VERSION ?= 1.9.0

# 70 V100 | 75 T4/RTX20 | 80 A100 | 86 A40/A10/RTX30 | 89 L40S/RTX40 | 90 H100
# 90-virtual keeps PTX around so newer cards still work via driver JIT.
CUDA_ARCHS ?= 70-real;75-real;80-real;86-real;89-real;90-real;90-virtual

# Add --gpus all only if this host can actually provide one.
GPU_FLAG := $(shell nvidia-smi -L >/dev/null 2>&1 && echo "--gpus all")

BUILD_ARGS := \
	--build-arg CUDA_TAG=$(CUDA_TAG) \
	--build-arg UBUNTU_TAG=$(UBUNTU_TAG) \
	--build-arg RUST_VERSION=$(RUST_VERSION) \
	--build-arg CONCRETE_VERSION=$(CONCRETE_VERSION) \
	--build-arg CONCRETE_ML_VERSION=$(CONCRETE_ML_VERSION)

# -it only when a terminal is attached; otherwise `docker run -it` fails with
# "the input device is not a TTY" under CI or `make bench > log`.
TTY_FLAG := $(shell [ -t 0 ] && echo "-it")

RUN := docker run --rm $(TTY_FLAG) $(GPU_FLAG) \
	--ipc=host --ulimit memlock=-1 --ulimit stack=67108864 \
	-v "$(CURDIR)/examples:/workspace/examples" \
	-v "$(CURDIR)/scripts:/workspace/scripts" \
	-v "$(CURDIR)/notes:/workspace/notes" \
	-w /workspace

# $(RUN) above is the *correctness* profile: default containment, nothing
# special. Measurement needs more, and each flag buys one specific thing:
#
#   --cap-add=SYS_ADMIN   GPU performance counters. Without it ncu and any
#                         CUPTI collection fail with ERR_NVGPUCTRPERM -- and
#                         the host also needs NVreg_RestrictProfilingToAdminUsers=0,
#                         which only ./docker/cloudlab-prep.sh can set.
#   --cap-add=PERFMON     perf_event_open, which Docker's default seccomp
#   + seccomp=unconfined  profile blocks outright.
#   --cap-add=SYS_NICE    sched_setscheduler/SCHED_FIFO, negative nice, and
#   + ulimit rtprio       numactl --membind.
#   --pid=host            nvidia-smi's per-process table is empty otherwise;
#                         the PID namespace hides the very processes you want.
#   --cpuset-cpus         affinity WITHOUT a CFS quota. Never use --cpus here:
#                         quota throttling stops the container at 100ms period
#                         boundaries and produces bimodal latency that looks
#                         exactly like a scheduler pathology you would then go
#                         chase for a day.
#
# These weaken containment, so they stay in a separate profile -- you always
# know which numbers came from which environment.
CPUSET ?= 0-$(shell echo $$(( $$(nproc) - 1 )))

# entrypoint.sh infers these from nproc. That is fine for a smoke test, but
# under --cpuset-cpus only sched_getaffinity-based paths follow the mask;
# anything reading /proc/cpuinfo or /sys topology still sees every host core.
# On a 64-core node pinned to 8 that is an 8x oversubscription which quietly
# wrecks a thread-scaling curve. Set them explicitly for anything you quote.
OMP_NUM_THREADS  ?= $(shell nproc)
SDFG_NUM_THREADS ?= $(shell nproc)

MEASURE := docker run --rm $(TTY_FLAG) $(GPU_FLAG) \
	--ipc=host --pid=host \
	--cap-add=SYS_ADMIN --cap-add=PERFMON --cap-add=SYS_NICE \
	--security-opt seccomp=unconfined \
	--ulimit memlock=-1 --ulimit stack=67108864 --ulimit rtprio=99 \
	--cpuset-cpus="$(CPUSET)" \
	-e OMP_NUM_THREADS="$(OMP_NUM_THREADS)" \
	-e SDFG_NUM_THREADS="$(SDFG_NUM_THREADS)" \
	-v "$(CURDIR)/examples:/workspace/examples" \
	-v "$(CURDIR)/scripts:/workspace/scripts" \
	-v "$(CURDIR)/notes:/workspace/notes" \
	-w /workspace

SWEEP_DIR := /workspace/examples/concrete-python/benchmark-06-30
STAMP      = $(shell date +%Y%m%d-%H%M%S)
SECS      ?= 30

.DEFAULT_GOAL := help
.PHONY: help build build-tfhe-gpu build-compiler shell bench bench-gpu \
        preflight demo demo-ml demo-tfhe demo-tfhe-gpu host-setup \
        cloudlab-check cloudlab-prep cloudlab-revert \
        shell-measure bench-measure profile-nsys profile-ncu perf-host \
        save load clean

help: ## Show this help
	@echo "FHE research environment -- Docker targets"
	@echo
	@grep -hE '^[a-zA-Z_-]+:.*?## ' $(MAKEFILE_LIST) \
		| awk 'BEGIN{FS=":.*?## "}{printf "  \033[36m%-18s\033[0m %s\n",$$1,$$2}'
	@echo
	@echo "  GPU on this host: $(if $(GPU_FLAG),yes,no -- containers run CPU-only)"
	@echo "  Image:            $(IMAGE):$(TAG)   (CUDA $(CUDA_TAG))"
	@echo

# ---------------------------------------------------------------- build ----
build: ## Build the default image (Concrete GPU + CUDA + Rust). ~10 min
	docker build -f $(DOCKERFILE) --target runtime $(BUILD_ARGS) \
		-t $(IMAGE):$(TAG) .

build-tfhe-gpu: ## Build tfhe-rs against the CUDA backend. Long; run on the GPU node
	@echo "Compiling the CUDA backend for: $(CUDA_ARCHS)"
	@echo "This takes tens of minutes to hours. Prefer a many-core GPU node."
	docker build -f $(DOCKERFILE) --target tfhe-gpu $(BUILD_ARGS) \
		--build-arg CUDA_ARCHS="$(CUDA_ARCHS)" \
		-t $(IMAGE):tfhe-gpu .

build-compiler: ## Build the Concrete MLIR compiler from source. Hours, tens of GB
	docker build -f $(DOCKERFILE) --target compiler-src $(BUILD_ARGS) \
		--build-arg CUDA_ARCHS="$(CUDA_ARCHS)" \
		-t $(IMAGE):compiler .

# ------------------------------------------------------------------ run ----
shell: ## Interactive shell in the container
	$(RUN) $(IMAGE):$(TAG) bash

preflight: ## Report driver, GPU, compute capability and Concrete GPU support
	$(RUN) $(IMAGE):$(TAG) fhe-preflight

bench: ## Run the A-E benchmark sweep on CPU
	$(RUN) -w /workspace/examples/concrete-python/benchmark-06-30 \
		$(IMAGE):$(TAG) python runtime_sweep.py

bench-gpu: ## Run the A-E benchmark sweep with GPU offload enabled
	$(RUN) -e FHE_USE_GPU=1 -w /workspace/examples/concrete-python/benchmark-06-30 \
		$(IMAGE):$(TAG) python runtime_sweep.py

# ---------------------------------------------------------------- demos ----
demo: ## Concrete-Python smoke test
	$(RUN) $(IMAGE):$(TAG) python examples/concrete-python/add_demo.py

demo-ml: ## Concrete-ML smoke test
	$(RUN) $(IMAGE):$(TAG) with-concrete-ml python examples/concrete-ml/logreg_simulate.py

demo-tfhe: ## tfhe-rs CPU smoke test (compiles on first run)
	$(RUN) -w /workspace/examples/tfhe-rs-demo $(IMAGE):$(TAG) cargo run --release

demo-tfhe-gpu: ## tfhe-rs GPU smoke test (needs make build-tfhe-gpu)
	$(RUN) $(IMAGE):tfhe-gpu tfhe-rs-gpu-demo

# ------------------------------------------------------------- cloudlab ----
# Run cloudlab-prep once per node instantiation. CloudLab reimages the disk
# every time, so none of it survives to the next experiment.
cloudlab-check: ## Verify this host is ready for measurement runs (no sudo needed)
	@./docker/cloudlab-prep.sh --check

cloudlab-prep: ## Apply host tuning + unlock profiling counters (needs sudo; may need reboot)
	sudo ./docker/cloudlab-prep.sh --apply

cloudlab-revert: ## Undo the host tuning before releasing the node
	sudo ./docker/cloudlab-prep.sh --revert

# ---------------------------------------------------------- measurement ----
# Every target here gates on cloudlab-check first: a number collected on an
# unprepared node is worse than no number, because it looks valid.
shell-measure: cloudlab-check ## Shell with profiling capabilities granted
	$(MEASURE) $(IMAGE):$(TAG) bash

bench-measure: cloudlab-check ## A-E sweep with GPU offload, profiling caps and pinned CPUs
	$(MEASURE) -e FHE_USE_GPU=1 -w $(SWEEP_DIR) \
		$(IMAGE):$(TAG) python runtime_sweep.py

profile-nsys: cloudlab-check ## Timeline profile of the sweep (CUDA + OpenMP + osrt)
	$(MEASURE) -e FHE_USE_GPU=1 -w $(SWEEP_DIR) $(IMAGE):$(TAG) \
		nsys profile --trace=cuda,nvtx,osrt,openmp --force-overwrite=true \
		--output=results/nsys-$(STAMP) python runtime_sweep.py

profile-ncu: cloudlab-check ## Per-kernel counters for the first PBS kernels (slow)
	$(MEASURE) -e FHE_USE_GPU=1 -w $(SWEEP_DIR) $(IMAGE):$(TAG) \
		ncu --target-processes all --set full --launch-count 20 \
		--export results/ncu-$(STAMP) --force-overwrite \
		python runtime_sweep.py

perf-host: ## System-wide perf record on the HOST while a run is in flight (SECS=30)
	@echo "Recording $(SECS)s system-wide. Container threads are ordinary host"
	@echo "threads, so this sees them without touching the container at all."
	sudo perf record -F 999 -a -g -o perf-$(STAMP).data -- sleep $(SECS)

# ----------------------------------------------------------------- misc ----
host-setup: ## Install Docker + NVIDIA Container Toolkit on this host (needs sudo)
	sudo ./docker/host-setup.sh

save: ## Export the image to a tarball for transfer to an offline node
	docker save $(IMAGE):$(TAG) | gzip > $(IMAGE)-$(TAG).tar.gz
	@echo "wrote $(IMAGE)-$(TAG).tar.gz"

load: ## Import an image tarball produced by `make save`
	gunzip -c $(IMAGE)-$(TAG).tar.gz | docker load

clean: ## Remove built images
	-docker rmi $(IMAGE):$(TAG) $(IMAGE):tfhe-gpu $(IMAGE):compiler
