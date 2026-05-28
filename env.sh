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
