import argparse
import json
import os
import statistics
import time
from datetime import datetime, timezone
from pathlib import Path

import numpy as np
from concrete import fhe


@fhe.compiler({"x": "encrypted"})
def linear(x):
    # Linear encrypted work is expected to be cheap because it usually avoids PBS.
    return x + 1


@fhe.compiler({"x": "encrypted"})
def nonlinear(x):
    # Nonlinear encrypted work usually lowers to lookup-table / PBS-style work.
    return x ** 2 + 1


@fhe.compiler({"x": "encrypted", "y": "encrypted"})
def independent(x, y):
    # Two independent nonlinear branches for testing dataflow parallelism.
    a = x ** 2 + 1
    b = y ** 2 + 1
    return a + b


def parse_args():
    parser = argparse.ArgumentParser(
        description="Run one Concrete-Python CPU runtime benchmark configuration."
    )
    parser.add_argument("--experiment-name", required=True)
    parser.add_argument(
        "--workload",
        choices=["linear", "nonlinear", "independent"],
        required=True,
    )
    parser.add_argument(
        "--width",
        type=int,
        required=True,
        help="Number of integer elements in each encrypted vector input.",
    )
    parser.add_argument("--inputset-samples", type=int, required=True)
    parser.add_argument("--runs", type=int, required=True)
    parser.add_argument("--warmups", type=int, required=True)
    parser.add_argument("--loop-parallelize", type=int, choices=[0, 1], default=1)
    parser.add_argument("--dataflow-parallelize", type=int, choices=[0, 1], default=0)
    parser.add_argument(
        "--use-gpu",
        type=int,
        choices=[0, 1],
        default=0,
        help="Defaults to 0. This benchmark is CPU-only unless explicitly changed.",
    )
    parser.add_argument("--output-json", default="")
    return parser.parse_args()


def make_vector(rng, width):
    return rng.integers(0, 8, size=(width,), dtype=np.int64)


def make_inputset(workload, width, samples):
    rng = np.random.default_rng(0)

    if workload == "independent":
        return [(make_vector(rng, width), make_vector(rng, width)) for _ in range(samples)]

    return [make_vector(rng, width) for _ in range(samples)]


def make_test_values(workload, width, count):
    rng = np.random.default_rng(1)

    if workload == "independent":
        return [(make_vector(rng, width), make_vector(rng, width)) for _ in range(count)]

    return [make_vector(rng, width) for _ in range(count)]


def compile_workload(workload_name, inputset, configuration):
    if workload_name == "linear":
        return linear.compile(inputset, configuration=configuration)

    if workload_name == "nonlinear":
        return nonlinear.compile(inputset, configuration=configuration)

    if workload_name == "independent":
        return independent.compile(inputset, configuration=configuration)

    raise ValueError(f"Unknown workload: {workload_name}")


def expected_clear_result(workload_name, value):
    if workload_name == "linear":
        return value + 1

    if workload_name == "nonlinear":
        return value ** 2 + 1

    if workload_name == "independent":
        x, y = value
        return (x ** 2 + 1) + (y ** 2 + 1)

    raise ValueError(f"Unknown workload: {workload_name}")


def run_encrypted(circuit, workload_name, value):
    if workload_name == "independent":
        x, y = value
        return circuit.encrypt_run_decrypt(x, y)

    return circuit.encrypt_run_decrypt(value)


def main():
    args = parse_args()

    if args.width <= 0:
        raise ValueError("--width must be positive")
    if args.inputset_samples <= 0:
        raise ValueError("--inputset-samples must be positive")
    if args.runs <= 0:
        raise ValueError("--runs must be positive")
    if args.warmups < 0:
        raise ValueError("--warmups must be non-negative")

    inputset = make_inputset(args.workload, args.width, args.inputset_samples)

    # CPU-only by default: use_gpu is 0 in the sweep because this laptop does not
    # measure concrete-cuda / GPUDFG execution.
    configuration = fhe.Configuration(
        loop_parallelize=bool(args.loop_parallelize),
        dataflow_parallelize=bool(args.dataflow_parallelize),
        use_gpu=bool(args.use_gpu),
        compiler_verbose_mode=False,
        compiler_debug_mode=False,
    )

    compile_start = time.perf_counter()
    circuit = compile_workload(args.workload, inputset, configuration)
    compile_end = time.perf_counter()

    keygen_start = time.perf_counter()
    circuit.keygen()
    keygen_end = time.perf_counter()

    test_values = make_test_values(args.workload, args.width, args.warmups + args.runs)
    timings = []

    for index, value in enumerate(test_values):
        expected = expected_clear_result(args.workload, value)

        start = time.perf_counter()
        result = run_encrypted(circuit, args.workload, value)
        end = time.perf_counter()

        if not np.array_equal(result, expected):
            raise AssertionError(
                f"Incorrect result for {args.workload}: got {result}, expected {expected}"
            )

        if index >= args.warmups:
            timings.append(end - start)

    # The median is useful because encrypted runtime can have occasional noisy
    # outliers from scheduling or other OS activity.
    record = {
        "timestamp": datetime.now(timezone.utc).isoformat(),
        "experiment_name": args.experiment_name,
        "workload": args.workload,
        "width": args.width,
        "inputset_samples": args.inputset_samples,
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
        "python_executable": os.sys.executable,
        "working_directory": os.getcwd(),
    }

    json_text = json.dumps(record, indent=2)
    print(json_text)

    if args.output_json:
        output_path = Path(args.output_json)
        output_path.parent.mkdir(parents=True, exist_ok=True)
        output_path.write_text(json_text + "\n", encoding="utf-8")


if __name__ == "__main__":
    main()
