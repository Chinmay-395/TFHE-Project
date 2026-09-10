import csv
import json
import os
import subprocess
import sys
from datetime import datetime, timezone
from pathlib import Path


ROOT = Path(__file__).resolve().parent
WORKER = ROOT / "runtime_worker.py"
RESULTS_DIR = ROOT / "results"
CONSOLE_OUTPUT = ROOT / "console_output.md"

RUNS = 5
WARMUPS = 2
INPUTSET_SAMPLES = 20

# CPU-only unless asked otherwise. Set FHE_USE_GPU=1 to offload to CUDA; the
# Docker image wires this up for you (make bench-gpu). Every result row and
# the console log record the value that was actually used, so CPU and GPU
# sweeps stay distinguishable after the fact.
USE_GPU = int(os.environ.get("FHE_USE_GPU", "0"))

CSV_COLUMNS = [
    "experiment_name",
    "combo_id",
    "status",
    "workload",
    "width",
    "omp_threads",
    "loop_parallelize",
    "dataflow_parallelize",
    "use_gpu",
    "compile_seconds",
    "keygen_seconds",
    "run_mean_seconds",
    "run_median_seconds",
    "run_min_seconds",
    "run_max_seconds",
    "output_json",
    "error_output",
]


EXPERIMENTS = [
    {
        "name": "A_linear_vs_nonlinear",
        "purpose": "Compare cheap linear encrypted work with nonlinear PBS-style work.",
        "combos": [
            {"workload": "linear", "width": 16, "omp_threads": 4, "loop_parallelize": 1, "dataflow_parallelize": 0},
            {"workload": "nonlinear", "width": 16, "omp_threads": 4, "loop_parallelize": 1, "dataflow_parallelize": 0},
        ],
    },
    {
        "name": "B_width_scaling",
        "purpose": "Test how runtime changes as encrypted vector width increases.",
        "combos": [
            {"workload": "nonlinear", "width": width, "omp_threads": 4, "loop_parallelize": 1, "dataflow_parallelize": 0}
            for width in [4, 8, 16, 32]
        ],
    },
    {
        "name": "C_omp_thread_scaling",
        "purpose": "Test whether more OpenMP CPU threads improve runtime.",
        "combos": [
            {"workload": "nonlinear", "width": 32, "omp_threads": omp, "loop_parallelize": 1, "dataflow_parallelize": 0}
            for omp in [1, 2, 4, 8]
        ],
    },
    {
        "name": "D_loop_parallelize",
        "purpose": "Test Concrete loop-level parallelism.",
        "combos": [
            {"workload": "nonlinear", "width": 32, "omp_threads": 4, "loop_parallelize": loop, "dataflow_parallelize": 0}
            for loop in [0, 1]
        ],
    },
    {
        "name": "E_dataflow_parallelize",
        "purpose": "Test whether independent computation branches benefit from dataflow parallelism.",
        "combos": [
            {"workload": "independent", "width": 16, "omp_threads": 4, "loop_parallelize": 1, "dataflow_parallelize": dataflow}
            for dataflow in [0, 1]
        ],
    },
]


def timestamp():
    return datetime.now(timezone.utc).isoformat()


def ensure_result_folders():
    RESULTS_DIR.mkdir(parents=True, exist_ok=True)

    for experiment in EXPERIMENTS:
        experiment_dir = RESULTS_DIR / experiment["name"]
        (experiment_dir / "raw_json").mkdir(parents=True, exist_ok=True)


def command_for(combo, output_json, experiment_name):
    return [
        sys.executable,
        str(WORKER),
        "--experiment-name",
        experiment_name,
        "--workload",
        combo["workload"],
        "--width",
        str(combo["width"]),
        "--inputset-samples",
        str(INPUTSET_SAMPLES),
        "--runs",
        str(RUNS),
        "--warmups",
        str(WARMUPS),
        "--loop-parallelize",
        str(combo["loop_parallelize"]),
        "--dataflow-parallelize",
        str(combo["dataflow_parallelize"]),
        "--use-gpu",
        str(USE_GPU),
        "--output-json",
        str(output_json),
    ]


def log_console(experiment_name, combo_id, cmd, env_overrides, completed):
    with CONSOLE_OUTPUT.open("a", encoding="utf-8") as output:
        output.write(f"\n## {timestamp()} | {experiment_name} | combo {combo_id}\n\n")
        output.write("Command:\n\n")
        output.write("```text\n")
        output.write(" ".join(cmd))
        output.write("\n```\n\n")
        output.write("Environment variables set:\n\n")
        output.write("```text\n")
        for key, value in env_overrides.items():
            output.write(f"{key}={value}\n")
        output.write("```\n\n")
        output.write(f"Return code: {completed.returncode}\n\n")
        output.write("stdout:\n\n")
        output.write("```text\n")
        output.write(completed.stdout)
        if completed.stdout and not completed.stdout.endswith("\n"):
            output.write("\n")
        output.write("```\n\n")
        output.write("stderr:\n\n")
        output.write("```text\n")
        output.write(completed.stderr)
        if completed.stderr and not completed.stderr.endswith("\n"):
            output.write("\n")
        output.write("```\n")


def row_from_record(experiment_name, combo_id, combo, output_json, record):
    return {
        "experiment_name": experiment_name,
        "combo_id": combo_id,
        "status": "ok",
        "workload": combo["workload"],
        "width": combo["width"],
        "omp_threads": combo["omp_threads"],
        "loop_parallelize": combo["loop_parallelize"],
        "dataflow_parallelize": combo["dataflow_parallelize"],
        "use_gpu": USE_GPU,
        "compile_seconds": record["compile_seconds"],
        "keygen_seconds": record["keygen_seconds"],
        "run_mean_seconds": record["run_mean_seconds"],
        "run_median_seconds": record["run_median_seconds"],
        "run_min_seconds": record["run_min_seconds"],
        "run_max_seconds": record["run_max_seconds"],
        "output_json": str(output_json),
        "error_output": "",
    }


def failed_row(experiment_name, combo_id, combo, output_json, stdout, stderr):
    error_output = (stdout + "\n" + stderr)[-4000:]

    return {
        "experiment_name": experiment_name,
        "combo_id": combo_id,
        "status": "failed",
        "workload": combo["workload"],
        "width": combo["width"],
        "omp_threads": combo["omp_threads"],
        "loop_parallelize": combo["loop_parallelize"],
        "dataflow_parallelize": combo["dataflow_parallelize"],
        "use_gpu": USE_GPU,
        "compile_seconds": "",
        "keygen_seconds": "",
        "run_mean_seconds": "",
        "run_median_seconds": "",
        "run_min_seconds": "",
        "run_max_seconds": "",
        "output_json": str(output_json),
        "error_output": error_output,
    }


def run_one(experiment_name, combo_id, combo):
    experiment_dir = RESULTS_DIR / experiment_name
    output_json = experiment_dir / "raw_json" / f"combo_{combo_id:03d}.json"

    env = os.environ.copy()
    env_overrides = {
        # OMP_NUM_THREADS controls how many CPU threads OpenMP may use.
        "OMP_NUM_THREADS": str(combo["omp_threads"]),
    }
    env.update(env_overrides)

    cmd = command_for(combo, output_json, experiment_name)

    print(f"[{timestamp()}] Running {experiment_name} combo {combo_id}: {combo}")

    completed = subprocess.run(
        cmd,
        cwd=str(ROOT),
        env=env,
        text=True,
        stdout=subprocess.PIPE,
        stderr=subprocess.PIPE,
        check=False,
    )

    log_console(experiment_name, combo_id, cmd, env_overrides, completed)

    if completed.returncode != 0:
        print(f"  failed with return code {completed.returncode}")
        return failed_row(
            experiment_name,
            combo_id,
            combo,
            output_json,
            completed.stdout,
            completed.stderr,
        )

    try:
        record = json.loads(output_json.read_text(encoding="utf-8"))
    except Exception as exc:
        print(f"  failed to read JSON: {exc}")
        return failed_row(
            experiment_name,
            combo_id,
            combo,
            output_json,
            completed.stdout,
            completed.stderr + f"\nCould not read output JSON: {type(exc).__name__}: {exc}",
        )

    print(
        "  ok: median runtime "
        f"{record['run_median_seconds']:.6f}s, mean {record['run_mean_seconds']:.6f}s"
    )
    return row_from_record(experiment_name, combo_id, combo, output_json, record)


def write_csv(path, rows):
    path.parent.mkdir(parents=True, exist_ok=True)

    with path.open("w", newline="", encoding="utf-8") as output:
        writer = csv.DictWriter(output, fieldnames=CSV_COLUMNS)
        writer.writeheader()
        for row in rows:
            writer.writerow({column: row.get(column, "") for column in CSV_COLUMNS})


def main():
    ensure_result_folders()
    CONSOLE_OUTPUT.write_text(
        "# Concrete-Python CPU Runtime Sweep Console Output\n\n"
        f"Started: {timestamp()}\n\n"
        f"use_gpu={USE_GPU} for all runs in this sweep "
        f"({'GPU offload enabled' if USE_GPU else 'CPU only'}).\n",
        encoding="utf-8",
    )

    all_rows = []

    for experiment in EXPERIMENTS:
        experiment_name = experiment["name"]
        print(f"\n=== {experiment_name} ===")
        print(experiment["purpose"])

        rows = []
        for combo_id, combo in enumerate(experiment["combos"]):
            row = run_one(experiment_name, combo_id, combo)
            rows.append(row)
            all_rows.append(row)

        write_csv(RESULTS_DIR / experiment_name / "results.csv", rows)

    write_csv(RESULTS_DIR / "summary.csv", all_rows)

    print(f"\nWrote aggregate summary: {RESULTS_DIR / 'summary.csv'}")
    print(f"Wrote console log: {CONSOLE_OUTPUT}")


if __name__ == "__main__":
    main()
