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

.DEFAULT_GOAL := help
.PHONY: help build build-tfhe-gpu build-compiler shell bench bench-gpu \
        preflight demo demo-ml demo-tfhe demo-tfhe-gpu host-setup \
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
