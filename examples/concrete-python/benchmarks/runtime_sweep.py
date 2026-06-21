import csv
import itertools
import json
import os
import subprocess
import sys
from pathlib import Path


ROOT = Path(__file__).resolve().parent
WORKER = ROOT / "runtime_worker.py"
RESULTS_DIR = ROOT / "results"
RESULTS_DIR.mkdir(exist_ok=True)


def run_one(combo_id, combo):
    env = os.environ.copy()

    if combo["omp_threads"] is not None:
        env["OMP_NUM_THREADS"] = str(combo["omp_threads"])

    # These are mainly useful for CUDA/GPUDFG runs.
    # Keeping them recorded here makes the same script portable to a GPU server.
    if combo["sdfg_threads"] is not None:
        env["SDFG_NUM_THREADS"] = str(combo["sdfg_threads"])
    if combo["sdfg_gpus"] is not None:
        env["SDFG_NUM_GPUS"] = str(combo["sdfg_gpus"])
    if combo["device_to_core_ratio"] is not None:
        env["SDFG_DEVICE_TO_CORE_RATIO"] = str(combo["device_to_core_ratio"])

    output_json = RESULTS_DIR / f"result_{combo_id:03d}.json"

    cmd = [
        sys.executable,
        str(WORKER),
        "--width",
        str(combo["width"]),
        "--runs",
        str(combo["runs"]),
        "--warmups",
        str(combo["warmups"]),
        "--loop-parallelize",
        str(int(combo["loop_parallelize"])),
        "--dataflow-parallelize",
        str(int(combo["dataflow_parallelize"])),
        "--use-gpu",
        str(int(combo["use_gpu"])),
        "--output-json",
        str(output_json),
    ]

    print()
    print("=" * 80)
    print(f"Running combo {combo_id}")
    print(json.dumps(combo, indent=2))
    print("=" * 80)

    completed = subprocess.run(
        cmd,
        env=env,
        text=True,
        stdout=subprocess.PIPE,
        stderr=subprocess.STDOUT,
        check=False,
    )

    print(completed.stdout)

    if completed.returncode != 0:
        return {
            **combo,
            "combo_id": combo_id,
            "status": "failed",
            "error_output": completed.stdout[-4000:],
        }

    record = json.loads(output_json.read_text())
    return {
        **combo,
        "combo_id": combo_id,
        "status": "ok",
        "compile_seconds": record["compile_seconds"],
        "keygen_seconds": record["keygen_seconds"],
        "run_mean_seconds": record["run_mean_seconds"],
        "run_median_seconds": record["run_median_seconds"],
        "run_min_seconds": record["run_min_seconds"],
        "run_max_seconds": record["run_max_seconds"],
    }


def main():
    # CPU-only sweep for your current laptop.
    widths = [4, 8, 16, 32]
    omp_threads = [1, 2, 4, 8]
    loop_parallelize_options = [0, 1]
    dataflow_parallelize_options = [0, 1]

    combos = []

    for width, omp, loop_p, dataflow_p in itertools.product(
        widths,
        omp_threads,
        loop_parallelize_options,
        dataflow_parallelize_options,
    ):
        combos.append(
            {
                "width": width,
                "runs": 10,
                "warmups": 3,
                "omp_threads": omp,
                "sdfg_threads": None,
                "sdfg_gpus": None,
                "device_to_core_ratio": None,
                "loop_parallelize": loop_p,
                "dataflow_parallelize": dataflow_p,
                "use_gpu": 0,
            }
        )

    rows = []

    for combo_id, combo in enumerate(combos):
        rows.append(run_one(combo_id, combo))

    csv_path = RESULTS_DIR / "summary.csv"

    fieldnames = [
        "combo_id",
        "status",
        "width",
        "omp_threads",
        "sdfg_threads",
        "sdfg_gpus",
        "device_to_core_ratio",
        "loop_parallelize",
        "dataflow_parallelize",
        "use_gpu",
        "compile_seconds",
        "keygen_seconds",
        "run_mean_seconds",
        "run_median_seconds",
        "run_min_seconds",
        "run_max_seconds",
        "error_output",
    ]

    with csv_path.open("w", newline="") as f:
        writer = csv.DictWriter(f, fieldnames=fieldnames)
        writer.writeheader()
        for row in rows:
            writer.writerow({key: row.get(key, "") for key in fieldnames})

    print()
    print(f"Wrote {csv_path}")


if __name__ == "__main__":
    main()