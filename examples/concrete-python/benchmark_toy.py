import argparse
import os
import statistics
import subprocess
import sys
import tempfile
import time
from pathlib import Path

CAPTURE_ENV_VAR = "BENCHMARK_TOY_OUTPUT_CAPTURED"
CONSOLE_OUTPUT_FILENAME = "console_output.txt"


def parse_args():
    parser = argparse.ArgumentParser()
    parser.add_argument(
        "--gpu",
        action="store_true",
        help="Compile and run with GPU backend. Requires Concrete GPU wheel and CUDA-capable machine.",
    )
    parser.add_argument(
        "--x",
        type=int,
        default=5,
        help="Input value to test. Must be inside the inputset range.",
    )
    parser.add_argument(
        "--input-max",
        type=int,
        default=8,
        help="Compile inputset will be range(input_max). Default range(8), valid x = 0..7.",
    )
    parser.add_argument(
        "--runs",
        type=int,
        default=100,
        help="Number of encrypted run() repetitions to benchmark after warmup.",
    )
    parser.add_argument(
        "--warmups",
        type=int,
        default=10,
        help="Number of warmup encrypted run() calls before measuring.",
    )
    parser.add_argument(
        "--artifacts-dir",
        type=str,
        default=None,
        help="Directory for artifacts and console output. Defaults to artifacts_toy_cpu or artifacts_toy_gpu.",
    )
    return parser.parse_args()


def get_artifacts_dir(args):
    default_dir = "artifacts_toy_gpu" if args.gpu else "artifacts_toy_cpu"
    return Path(args.artifacts_dir or default_dir)


def run_and_capture_output(args):
    artifacts_dir = get_artifacts_dir(args)
    artifacts_dir.mkdir(parents=True, exist_ok=True)
    output_path = artifacts_dir / CONSOLE_OUTPUT_FILENAME

    env = os.environ.copy()
    env[CAPTURE_ENV_VAR] = "1"
    command = [sys.executable, "-u", str(Path(__file__).resolve()), *sys.argv[1:]]

    temporary_output = tempfile.NamedTemporaryFile(
        mode="w",
        encoding="utf-8",
        prefix=f".{artifacts_dir.name}-",
        suffix=".log",
        dir=artifacts_dir.parent,
        delete=False,
    )
    temporary_path = Path(temporary_output.name)

    try:
        with temporary_output as output_file:
            process = subprocess.Popen(
                command,
                env=env,
                stdout=subprocess.PIPE,
                stderr=subprocess.STDOUT,
                text=True,
                bufsize=1,
            )
            assert process.stdout is not None
            for line in process.stdout:
                sys.stdout.write(line)
                sys.stdout.flush()
                output_file.write(line)
                output_file.flush()

        return_code = process.wait()
        artifacts_dir.mkdir(parents=True, exist_ok=True)
        temporary_path.replace(output_path)
        return return_code
    except BaseException:
        temporary_path.unlink(missing_ok=True)
        raise


# Re-run under a pipe before importing Concrete so native output is captured too.
if __name__ == "__main__" and os.environ.get(CAPTURE_ENV_VAR) != "1":
    raise SystemExit(run_and_capture_output(parse_args()))


# Optional: set these before importing/using Concrete runtime heavily.
# You can also set them in the shell instead.
os.environ.setdefault("SDFG_NUM_GPUS", "1")
# Example: if your CPU has 8 threads and 1 GPU, use 7 CPU scheduler threads.
# os.environ.setdefault("SDFG_NUM_THREADS", "7")

from concrete import fhe


@fhe.compiler({"x": "encrypted"})
def toy(x):
    return x ** 2 + 1


def now():
    return time.perf_counter()


def measure(label, fn, repeats=1):
    times = []
    result = None

    for _ in range(repeats):
        t0 = now()
        result = fn()
        t1 = now()
        times.append(t1 - t0)

    avg = statistics.mean(times)
    med = statistics.median(times)

    print(f"{label}:")
    print(f"  avg    = {avg * 1000:.3f} ms")
    print(f"  median = {med * 1000:.3f} ms")
    print(f"  min    = {min(times) * 1000:.3f} ms")
    print(f"  max    = {max(times) * 1000:.3f} ms")
    print()

    return result, times


def get_stat(circuit, key):
    try:
        stats = circuit.statistics
        if isinstance(stats, dict):
            return stats.get(key)
        return getattr(stats, key, None)
    except Exception:
        return None


def main():
    args = parse_args()

    if args.x < 0 or args.x >= args.input_max:
        raise ValueError(
            f"x={args.x} is outside inputset range(0, {args.input_max}). "
            f"Use --input-max larger than x, e.g. --input-max {args.x + 1}."
        )

    backend = "GPU" if args.gpu else "CPU"
    print(f"Backend requested: {backend}")
    print(f"Inputset: range({args.input_max})")
    print(f"Test input x = {args.x}")
    print()

    # This helps confirm whether your installed Concrete package can see GPU support.
    if args.gpu:
        try:
            from concrete.compiler import check_gpu_available, check_gpu_enabled

            print("GPU availability checks:")
            print(f"  check_gpu_enabled()   = {check_gpu_enabled()}")
            print(f"  check_gpu_available() = {check_gpu_available()}")
            print()
        except Exception as exc:
            print("Could not run Concrete GPU checks.")
            print(f"Reason: {type(exc).__name__}: {exc}")
            print("Continuing anyway; compile will fail if GPU support is missing.")
            print()

    artifacts_dir = get_artifacts_dir(args)
    artifacts_dir.mkdir(parents=True, exist_ok=True)

    console_output_path = artifacts_dir / CONSOLE_OUTPUT_FILENAME
    print(f"Console output saved to: {console_output_path.resolve()}")
    print()

    artifacts = fhe.DebugArtifacts(str(artifacts_dir))

    configuration = fhe.Configuration(
        use_gpu=args.gpu,
        show_statistics=True,
        compiler_verbose_mode=True,
        compiler_debug_mode=False,
    )

    inputset = range(args.input_max)

    # Compile benchmark
    t0 = now()
    circuit = toy.compile(
        inputset,
        configuration=configuration,
        artifacts=artifacts,
    )
    t1 = now()

    print("Compile:")
    print(f"  time = {(t1 - t0) * 1000:.3f} ms")
    print()

    artifacts.export()
    print(f"Debug artifacts exported to: {artifacts_dir.resolve()}")
    print()

    # Print useful stats if available
    pbs_count = get_stat(circuit, "programmable_bootstrap_count")
    if pbs_count is not None:
        print(f"Programmable bootstrap count: {pbs_count}")

    complexity = get_stat(circuit, "complexity")
    if complexity is not None:
        print(f"Complexity: {complexity}")

    print()

    # Key generation benchmark
    _, _ = measure("Key generation", lambda: circuit.keygen(), repeats=1)

    # Encrypt once, then repeatedly run the same ciphertext.
    # This isolates encrypted execution time from encryption/decryption time.
    x_enc, _ = measure("Encrypt one input", lambda: circuit.encrypt(args.x), repeats=1)

    # Warmup run calls. GPU timing especially needs warmup.
    for _ in range(args.warmups):
        _ = circuit.run(x_enc)

    # Encrypted run benchmark
    result_enc, run_times = measure(
        f"Encrypted run() over {args.runs} measured runs",
        lambda: circuit.run(x_enc),
        repeats=args.runs,
    )

    # Decrypt benchmark
    result, _ = measure("Decrypt result", lambda: circuit.decrypt(result_enc), repeats=1)

    expected = args.x ** 2 + 1
    print("Correctness:")
    print(f"  decrypted result = {result}")
    print(f"  expected result  = {expected}")
    print(f"  match            = {result == expected}")
    print()

    # Full encrypt-run-decrypt benchmark, closer to end-to-end user experience.
    def full_call():
        enc = circuit.encrypt(args.x)
        out_enc = circuit.run(enc)
        return circuit.decrypt(out_enc)

    full_result, _ = measure(
        "Full encrypt -> run -> decrypt",
        full_call,
        repeats=max(1, min(10, args.runs)),
    )

    print("Full call result:")
    print(f"  {full_result}")
    print()

    print("Notes:")
    print("  - Compile and keygen are one-time costs.")
    print("  - The run() benchmark is the one to compare CPU vs GPU execution.")
    print("  - For this tiny circuit, GPU may not look impressive because one PBS is small and launch overhead matters.")
    print("  - For larger circuits or batched PBS-heavy workloads, GPU becomes more meaningful.")


if __name__ == "__main__":
    main()
