import argparse
import json
import os
import statistics
import time
from pathlib import Path

import numpy as np
from concrete import fhe


def make_inputset(width: int, samples: int):
    rng = np.random.default_rng(0)
    return [rng.integers(0, 8, size=(width,), dtype=np.int64) for _ in range(samples)]


@fhe.compiler({"x": "encrypted"})
def workload(x):
    # Many elementwise nonlinear operations.
    # Each x_i ** 2 + 1 becomes TLU/PBS-like work.
    return x ** 2 + 1


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--width", type=int, default=16)
    parser.add_argument("--inputset-samples", type=int, default=20)
    parser.add_argument("--runs", type=int, default=10)
    parser.add_argument("--warmups", type=int, default=3)
    parser.add_argument("--loop-parallelize", type=int, choices=[0, 1], default=1)
    parser.add_argument("--dataflow-parallelize", type=int, choices=[0, 1], default=0)
    parser.add_argument("--use-gpu", type=int, choices=[0, 1], default=0)
    parser.add_argument("--output-json", type=str, default="")
    args = parser.parse_args()

    inputset = make_inputset(args.width, args.inputset_samples)

    configuration = fhe.Configuration(
        loop_parallelize=bool(args.loop_parallelize),
        dataflow_parallelize=bool(args.dataflow_parallelize),
        use_gpu=bool(args.use_gpu),
        compiler_verbose_mode=False,
        compiler_debug_mode=False,
    )

    compile_start = time.perf_counter()
    circuit = workload.compile(
        inputset,
        configuration=configuration,
    )
    compile_end = time.perf_counter()

    keygen_start = time.perf_counter()
    circuit.keygen()
    keygen_end = time.perf_counter()

    rng = np.random.default_rng(1)
    test_values = [
        rng.integers(0, 8, size=(args.width,), dtype=np.int64)
        for _ in range(args.warmups + args.runs)
    ]

    timings = []

    for i, x in enumerate(test_values):
        expected = x ** 2 + 1

        start = time.perf_counter()
        result = circuit.encrypt_run_decrypt(x)
        end = time.perf_counter()

        assert np.array_equal(result, expected)

        if i >= args.warmups:
            timings.append(end - start)

    record = {
        "width": args.width,
        "runs": args.runs,
        "warmups": args.warmups,
        "loop_parallelize": bool(args.loop_parallelize),
        "dataflow_parallelize": bool(args.dataflow_parallelize),
        "use_gpu": bool(args.use_gpu),
        "OMP_NUM_THREADS": os.environ.get("OMP_NUM_THREADS"),
        "SDFG_NUM_THREADS": os.environ.get("SDFG_NUM_THREADS"),
        "SDFG_NUM_GPUS": os.environ.get("SDFG_NUM_GPUS"),
        "SDFG_DEVICE_TO_CORE_RATIO": os.environ.get("SDFG_DEVICE_TO_CORE_RATIO"),
        "compile_seconds": compile_end - compile_start,
        "keygen_seconds": keygen_end - keygen_start,
        "run_mean_seconds": statistics.mean(timings),
        "run_median_seconds": statistics.median(timings),
        "run_min_seconds": min(timings),
        "run_max_seconds": max(timings),
        "run_all_seconds": timings,
    }

    print(json.dumps(record, indent=2))

    if args.output_json:
        Path(args.output_json).write_text(json.dumps(record, indent=2))


if __name__ == "__main__":
    main()
