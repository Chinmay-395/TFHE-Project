from concrete import fhe
from pathlib import Path

@fhe.compiler({"x": "encrypted", "y": "encrypted"})
def g(x, y):
    return x * y

inputset = [(i, j) for i in range(4) for j in range(4)]

artifacts_dir = "./artifacts_mul"
artifacts = fhe.DebugArtifacts(artifacts_dir)

configuration = fhe.Configuration(
    compiler_verbose_mode=True,
    compiler_debug_mode=True,
)

circuit = g.compile(
    inputset,
    configuration=configuration,
    artifacts=artifacts,
)

artifacts.export()

print("=== MLIR ===")
print(Path(artifacts_dir, "mlir.txt").read_text())