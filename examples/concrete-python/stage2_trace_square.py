# Example (new)
# File: examples/concrete-python/stage2_trace_square.py

from pathlib import Path
from concrete import fhe


ARTIFACTS_DIR = Path("artifacts_stage2_square")


@fhe.compiler({"x": "encrypted"})
def f(x):
    return x ** 2 + 1


def main():
    inputset = range(8)

    artifacts = fhe.DebugArtifacts(str(ARTIFACTS_DIR))

    configuration = fhe.Configuration(
        compiler_verbose_mode=True,
        compiler_debug_mode=True,
    )

    print("=== Stage 1: Python function ===")
    print("f(x) = x ** 2 + 1")
    print("inputset = range(8), so x is measured over 0..7")
    print()

    print("=== Compiling ===")
    circuit = f.compile(
        inputset=inputset,
        configuration=configuration,
        artifacts=artifacts,
    )

    artifacts.export()

    print()
    print("=== Stage 2/3: Computation graph ===")
    print(circuit.graph)

    print()
    print("=== Statistics ===")
    print(circuit.statistics)

    print()
    print("=== Run encrypted computation ===")
    circuit.keygen()

    x = 5
    x_enc = circuit.encrypt(x)
    result_enc = circuit.run(x_enc)
    result = circuit.decrypt(result_enc)

    print(f"Input: {x}")
    print(f"Decrypted result: {result}")
    print(f"Expected clear result: {x ** 2 + 1}")

    print()
    print("=== Exported artifacts ===")
    print(f"Artifacts written to: {ARTIFACTS_DIR.resolve()}")

    mlir_path = ARTIFACTS_DIR / "mlir.txt"
    if mlir_path.exists():
        print()
        print("=== First 120 lines of mlir.txt ===")
        lines = mlir_path.read_text().splitlines()
        for line in lines[:120]:
            print(line)
    else:
        print("mlir.txt was not found. Check exported artifact filenames.")


if __name__ == "__main__":
    main()