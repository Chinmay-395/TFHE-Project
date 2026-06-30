# Concrete-Python CPU Runtime Sweep Console Output

Started: 2026-06-30T20:24:17.756160+00:00

This sweep is CPU-only by default; use_gpu=0 for all requested runs.

## 2026-06-30T20:24:27.861402+00:00 | A_linear_vs_nonlinear | combo 0

Command:

```text
/home/chinmay395/coding/research_work/Prof-Hongyuan-Liu/hongyuan-liu-fhe/.venvs/concrete/bin/python /home/chinmay395/coding/research_work/Prof-Hongyuan-Liu/hongyuan-liu-fhe/examples/concrete-python/benchmark-06-30/runtime_worker.py --experiment-name A_linear_vs_nonlinear --workload linear --width 16 --inputset-samples 20 --runs 5 --warmups 2 --loop-parallelize 1 --dataflow-parallelize 0 --use-gpu 0 --output-json /home/chinmay395/coding/research_work/Prof-Hongyuan-Liu/hongyuan-liu-fhe/examples/concrete-python/benchmark-06-30/results/A_linear_vs_nonlinear/raw_json/combo_000.json
```

Environment variables set:

```text
OMP_NUM_THREADS=4
```

Return code: 0

stdout:

```text
{
  "timestamp": "2026-06-30T20:24:26.018872+00:00",
  "experiment_name": "A_linear_vs_nonlinear",
  "workload": "linear",
  "width": 16,
  "inputset_samples": 20,
  "runs": 5,
  "warmups": 2,
  "loop_parallelize": true,
  "dataflow_parallelize": false,
  "use_gpu": false,
  "OMP_NUM_THREADS": "4",
  "SDFG_NUM_THREADS": null,
  "SDFG_NUM_GPUS": null,
  "SDFG_DEVICE_TO_CORE_RATIO": null,
  "compile_seconds": 1.22697850700024,
  "keygen_seconds": 0.0038454929999716114,
  "run_mean_seconds": 0.006353785200008133,
  "run_median_seconds": 0.006167581999761751,
  "run_min_seconds": 0.005745107000166172,
  "run_max_seconds": 0.007080362000124296,
  "run_all_seconds": [
    0.006167581999761751,
    0.007080362000124296,
    0.005745107000166172,
    0.0068908729999748175,
    0.005885002000013628
  ],
  "python_executable": "/home/chinmay395/coding/research_work/Prof-Hongyuan-Liu/hongyuan-liu-fhe/.venvs/concrete/bin/python",
  "working_directory": "/home/chinmay395/coding/research_work/Prof-Hongyuan-Liu/hongyuan-liu-fhe/examples/concrete-python/benchmark-06-30"
}
```

stderr:

```text
/home/chinmay395/coding/research_work/Prof-Hongyuan-Liu/hongyuan-liu-fhe/.venvs/concrete/lib/python3.10/site-packages/concrete/__init__.py:1: UserWarning: pkg_resources is deprecated as an API. See https://setuptools.pypa.io/en/latest/pkg_resources.html. The pkg_resources package is slated for removal as early as 2025-11-30. Refrain from using this package or pin to Setuptools<81.
  __import__("pkg_resources").declare_namespace(__name__)
```

## 2026-06-30T20:24:33.868745+00:00 | A_linear_vs_nonlinear | combo 1

Command:

```text
/home/chinmay395/coding/research_work/Prof-Hongyuan-Liu/hongyuan-liu-fhe/.venvs/concrete/bin/python /home/chinmay395/coding/research_work/Prof-Hongyuan-Liu/hongyuan-liu-fhe/examples/concrete-python/benchmark-06-30/runtime_worker.py --experiment-name A_linear_vs_nonlinear --workload nonlinear --width 16 --inputset-samples 20 --runs 5 --warmups 2 --loop-parallelize 1 --dataflow-parallelize 0 --use-gpu 0 --output-json /home/chinmay395/coding/research_work/Prof-Hongyuan-Liu/hongyuan-liu-fhe/examples/concrete-python/benchmark-06-30/results/A_linear_vs_nonlinear/raw_json/combo_001.json
```

Environment variables set:

```text
OMP_NUM_THREADS=4
```

Return code: 0

stdout:

```text
{
  "timestamp": "2026-06-30T20:24:33.581310+00:00",
  "experiment_name": "A_linear_vs_nonlinear",
  "workload": "nonlinear",
  "width": 16,
  "inputset_samples": 20,
  "runs": 5,
  "warmups": 2,
  "loop_parallelize": true,
  "dataflow_parallelize": false,
  "use_gpu": false,
  "OMP_NUM_THREADS": "4",
  "SDFG_NUM_THREADS": null,
  "SDFG_NUM_GPUS": null,
  "SDFG_DEVICE_TO_CORE_RATIO": null,
  "compile_seconds": 0.271688499999982,
  "keygen_seconds": 0.9225646950003465,
  "run_mean_seconds": 0.2448047032001341,
  "run_median_seconds": 0.24253421800040087,
  "run_min_seconds": 0.23678978199995981,
  "run_max_seconds": 0.25468034200002876,
  "run_all_seconds": [
    0.23899745400012762,
    0.24253421800040087,
    0.25102172000015344,
    0.23678978199995981,
    0.25468034200002876
  ],
  "python_executable": "/home/chinmay395/coding/research_work/Prof-Hongyuan-Liu/hongyuan-liu-fhe/.venvs/concrete/bin/python",
  "working_directory": "/home/chinmay395/coding/research_work/Prof-Hongyuan-Liu/hongyuan-liu-fhe/examples/concrete-python/benchmark-06-30"
}
```

stderr:

```text
/home/chinmay395/coding/research_work/Prof-Hongyuan-Liu/hongyuan-liu-fhe/.venvs/concrete/lib/python3.10/site-packages/concrete/__init__.py:1: UserWarning: pkg_resources is deprecated as an API. See https://setuptools.pypa.io/en/latest/pkg_resources.html. The pkg_resources package is slated for removal as early as 2025-11-30. Refrain from using this package or pin to Setuptools<81.
  __import__("pkg_resources").declare_namespace(__name__)
```

## 2026-06-30T20:24:38.890316+00:00 | B_width_scaling | combo 0

Command:

```text
/home/chinmay395/coding/research_work/Prof-Hongyuan-Liu/hongyuan-liu-fhe/.venvs/concrete/bin/python /home/chinmay395/coding/research_work/Prof-Hongyuan-Liu/hongyuan-liu-fhe/examples/concrete-python/benchmark-06-30/runtime_worker.py --experiment-name B_width_scaling --workload nonlinear --width 4 --inputset-samples 20 --runs 5 --warmups 2 --loop-parallelize 1 --dataflow-parallelize 0 --use-gpu 0 --output-json /home/chinmay395/coding/research_work/Prof-Hongyuan-Liu/hongyuan-liu-fhe/examples/concrete-python/benchmark-06-30/results/B_width_scaling/raw_json/combo_000.json
```

Environment variables set:

```text
OMP_NUM_THREADS=4
```

Return code: 0

stdout:

```text
{
  "timestamp": "2026-06-30T20:24:38.597432+00:00",
  "experiment_name": "B_width_scaling",
  "workload": "nonlinear",
  "width": 4,
  "inputset_samples": 20,
  "runs": 5,
  "warmups": 2,
  "loop_parallelize": true,
  "dataflow_parallelize": false,
  "use_gpu": false,
  "OMP_NUM_THREADS": "4",
  "SDFG_NUM_THREADS": null,
  "SDFG_NUM_GPUS": null,
  "SDFG_DEVICE_TO_CORE_RATIO": null,
  "compile_seconds": 0.23178377299973363,
  "keygen_seconds": 0.8481446320001851,
  "run_mean_seconds": 0.1414120275998357,
  "run_median_seconds": 0.14346039599968208,
  "run_min_seconds": 0.12462201400012418,
  "run_max_seconds": 0.16077204699968206,
  "run_all_seconds": [
    0.14925018299982185,
    0.16077204699968206,
    0.14346039599968208,
    0.12895549799986838,
    0.12462201400012418
  ],
  "python_executable": "/home/chinmay395/coding/research_work/Prof-Hongyuan-Liu/hongyuan-liu-fhe/.venvs/concrete/bin/python",
  "working_directory": "/home/chinmay395/coding/research_work/Prof-Hongyuan-Liu/hongyuan-liu-fhe/examples/concrete-python/benchmark-06-30"
}
```

stderr:

```text
/home/chinmay395/coding/research_work/Prof-Hongyuan-Liu/hongyuan-liu-fhe/.venvs/concrete/lib/python3.10/site-packages/concrete/__init__.py:1: UserWarning: pkg_resources is deprecated as an API. See https://setuptools.pypa.io/en/latest/pkg_resources.html. The pkg_resources package is slated for removal as early as 2025-11-30. Refrain from using this package or pin to Setuptools<81.
  __import__("pkg_resources").declare_namespace(__name__)
```

## 2026-06-30T20:24:44.151546+00:00 | B_width_scaling | combo 1

Command:

```text
/home/chinmay395/coding/research_work/Prof-Hongyuan-Liu/hongyuan-liu-fhe/.venvs/concrete/bin/python /home/chinmay395/coding/research_work/Prof-Hongyuan-Liu/hongyuan-liu-fhe/examples/concrete-python/benchmark-06-30/runtime_worker.py --experiment-name B_width_scaling --workload nonlinear --width 8 --inputset-samples 20 --runs 5 --warmups 2 --loop-parallelize 1 --dataflow-parallelize 0 --use-gpu 0 --output-json /home/chinmay395/coding/research_work/Prof-Hongyuan-Liu/hongyuan-liu-fhe/examples/concrete-python/benchmark-06-30/results/B_width_scaling/raw_json/combo_001.json
```

Environment variables set:

```text
OMP_NUM_THREADS=4
```

Return code: 0

stdout:

```text
{
  "timestamp": "2026-06-30T20:24:43.928818+00:00",
  "experiment_name": "B_width_scaling",
  "workload": "nonlinear",
  "width": 8,
  "inputset_samples": 20,
  "runs": 5,
  "warmups": 2,
  "loop_parallelize": true,
  "dataflow_parallelize": false,
  "use_gpu": false,
  "OMP_NUM_THREADS": "4",
  "SDFG_NUM_THREADS": null,
  "SDFG_NUM_GPUS": null,
  "SDFG_DEVICE_TO_CORE_RATIO": null,
  "compile_seconds": 0.21313650699994469,
  "keygen_seconds": 0.8188800950001678,
  "run_mean_seconds": 0.22809385360005763,
  "run_median_seconds": 0.22532361200001105,
  "run_min_seconds": 0.20426747300007264,
  "run_max_seconds": 0.25227160500026,
  "run_all_seconds": [
    0.24554944700003034,
    0.22532361200001105,
    0.21305713099991408,
    0.20426747300007264,
    0.25227160500026
  ],
  "python_executable": "/home/chinmay395/coding/research_work/Prof-Hongyuan-Liu/hongyuan-liu-fhe/.venvs/concrete/bin/python",
  "working_directory": "/home/chinmay395/coding/research_work/Prof-Hongyuan-Liu/hongyuan-liu-fhe/examples/concrete-python/benchmark-06-30"
}
```

stderr:

```text
/home/chinmay395/coding/research_work/Prof-Hongyuan-Liu/hongyuan-liu-fhe/.venvs/concrete/lib/python3.10/site-packages/concrete/__init__.py:1: UserWarning: pkg_resources is deprecated as an API. See https://setuptools.pypa.io/en/latest/pkg_resources.html. The pkg_resources package is slated for removal as early as 2025-11-30. Refrain from using this package or pin to Setuptools<81.
  __import__("pkg_resources").declare_namespace(__name__)
```

## 2026-06-30T20:24:50.767411+00:00 | B_width_scaling | combo 2

Command:

```text
/home/chinmay395/coding/research_work/Prof-Hongyuan-Liu/hongyuan-liu-fhe/.venvs/concrete/bin/python /home/chinmay395/coding/research_work/Prof-Hongyuan-Liu/hongyuan-liu-fhe/examples/concrete-python/benchmark-06-30/runtime_worker.py --experiment-name B_width_scaling --workload nonlinear --width 16 --inputset-samples 20 --runs 5 --warmups 2 --loop-parallelize 1 --dataflow-parallelize 0 --use-gpu 0 --output-json /home/chinmay395/coding/research_work/Prof-Hongyuan-Liu/hongyuan-liu-fhe/examples/concrete-python/benchmark-06-30/results/B_width_scaling/raw_json/combo_002.json
```

Environment variables set:

```text
OMP_NUM_THREADS=4
```

Return code: 0

stdout:

```text
{
  "timestamp": "2026-06-30T20:24:50.514031+00:00",
  "experiment_name": "B_width_scaling",
  "workload": "nonlinear",
  "width": 16,
  "inputset_samples": 20,
  "runs": 5,
  "warmups": 2,
  "loop_parallelize": true,
  "dataflow_parallelize": false,
  "use_gpu": false,
  "OMP_NUM_THREADS": "4",
  "SDFG_NUM_THREADS": null,
  "SDFG_NUM_GPUS": null,
  "SDFG_DEVICE_TO_CORE_RATIO": null,
  "compile_seconds": 0.2953139050000573,
  "keygen_seconds": 1.0161808830002883,
  "run_mean_seconds": 0.274068351599999,
  "run_median_seconds": 0.27625554600035684,
  "run_min_seconds": 0.25669951600002605,
  "run_max_seconds": 0.2901150019997658,
  "run_all_seconds": [
    0.25669951600002605,
    0.2811703050001597,
    0.2901150019997658,
    0.27625554600035684,
    0.2661013889996866
  ],
  "python_executable": "/home/chinmay395/coding/research_work/Prof-Hongyuan-Liu/hongyuan-liu-fhe/.venvs/concrete/bin/python",
  "working_directory": "/home/chinmay395/coding/research_work/Prof-Hongyuan-Liu/hongyuan-liu-fhe/examples/concrete-python/benchmark-06-30"
}
```

stderr:

```text
/home/chinmay395/coding/research_work/Prof-Hongyuan-Liu/hongyuan-liu-fhe/.venvs/concrete/lib/python3.10/site-packages/concrete/__init__.py:1: UserWarning: pkg_resources is deprecated as an API. See https://setuptools.pypa.io/en/latest/pkg_resources.html. The pkg_resources package is slated for removal as early as 2025-11-30. Refrain from using this package or pin to Setuptools<81.
  __import__("pkg_resources").declare_namespace(__name__)
```

## 2026-06-30T20:24:58.504351+00:00 | B_width_scaling | combo 3

Command:

```text
/home/chinmay395/coding/research_work/Prof-Hongyuan-Liu/hongyuan-liu-fhe/.venvs/concrete/bin/python /home/chinmay395/coding/research_work/Prof-Hongyuan-Liu/hongyuan-liu-fhe/examples/concrete-python/benchmark-06-30/runtime_worker.py --experiment-name B_width_scaling --workload nonlinear --width 32 --inputset-samples 20 --runs 5 --warmups 2 --loop-parallelize 1 --dataflow-parallelize 0 --use-gpu 0 --output-json /home/chinmay395/coding/research_work/Prof-Hongyuan-Liu/hongyuan-liu-fhe/examples/concrete-python/benchmark-06-30/results/B_width_scaling/raw_json/combo_003.json
```

Environment variables set:

```text
OMP_NUM_THREADS=4
```

Return code: 0

stdout:

```text
{
  "timestamp": "2026-06-30T20:24:58.306833+00:00",
  "experiment_name": "B_width_scaling",
  "workload": "nonlinear",
  "width": 32,
  "inputset_samples": 20,
  "runs": 5,
  "warmups": 2,
  "loop_parallelize": true,
  "dataflow_parallelize": false,
  "use_gpu": false,
  "OMP_NUM_THREADS": "4",
  "SDFG_NUM_THREADS": null,
  "SDFG_NUM_GPUS": null,
  "SDFG_DEVICE_TO_CORE_RATIO": null,
  "compile_seconds": 0.3236049270003605,
  "keygen_seconds": 1.0894412259999626,
  "run_mean_seconds": 0.35919191259999933,
  "run_median_seconds": 0.3630941999999777,
  "run_min_seconds": 0.33664614899998924,
  "run_max_seconds": 0.3732853129999967,
  "run_all_seconds": [
    0.35260298699995474,
    0.37033091400007834,
    0.33664614899998924,
    0.3732853129999967,
    0.3630941999999777
  ],
  "python_executable": "/home/chinmay395/coding/research_work/Prof-Hongyuan-Liu/hongyuan-liu-fhe/.venvs/concrete/bin/python",
  "working_directory": "/home/chinmay395/coding/research_work/Prof-Hongyuan-Liu/hongyuan-liu-fhe/examples/concrete-python/benchmark-06-30"
}
```

stderr:

```text
/home/chinmay395/coding/research_work/Prof-Hongyuan-Liu/hongyuan-liu-fhe/.venvs/concrete/lib/python3.10/site-packages/concrete/__init__.py:1: UserWarning: pkg_resources is deprecated as an API. See https://setuptools.pypa.io/en/latest/pkg_resources.html. The pkg_resources package is slated for removal as early as 2025-11-30. Refrain from using this package or pin to Setuptools<81.
  __import__("pkg_resources").declare_namespace(__name__)
```

## 2026-06-30T20:25:10.352224+00:00 | C_omp_thread_scaling | combo 0

Command:

```text
/home/chinmay395/coding/research_work/Prof-Hongyuan-Liu/hongyuan-liu-fhe/.venvs/concrete/bin/python /home/chinmay395/coding/research_work/Prof-Hongyuan-Liu/hongyuan-liu-fhe/examples/concrete-python/benchmark-06-30/runtime_worker.py --experiment-name C_omp_thread_scaling --workload nonlinear --width 32 --inputset-samples 20 --runs 5 --warmups 2 --loop-parallelize 1 --dataflow-parallelize 0 --use-gpu 0 --output-json /home/chinmay395/coding/research_work/Prof-Hongyuan-Liu/hongyuan-liu-fhe/examples/concrete-python/benchmark-06-30/results/C_omp_thread_scaling/raw_json/combo_000.json
```

Environment variables set:

```text
OMP_NUM_THREADS=1
```

Return code: 0

stdout:

```text
{
  "timestamp": "2026-06-30T20:25:10.120940+00:00",
  "experiment_name": "C_omp_thread_scaling",
  "workload": "nonlinear",
  "width": 32,
  "inputset_samples": 20,
  "runs": 5,
  "warmups": 2,
  "loop_parallelize": true,
  "dataflow_parallelize": false,
  "use_gpu": false,
  "OMP_NUM_THREADS": "1",
  "SDFG_NUM_THREADS": null,
  "SDFG_NUM_GPUS": null,
  "SDFG_DEVICE_TO_CORE_RATIO": null,
  "compile_seconds": 0.3639990760002547,
  "keygen_seconds": 1.161113115000262,
  "run_mean_seconds": 1.0428956508000737,
  "run_median_seconds": 1.0255326530000275,
  "run_min_seconds": 0.9365286090001064,
  "run_max_seconds": 1.1819015340001897,
  "run_all_seconds": [
    1.1819015340001897,
    1.0255326530000275,
    0.9365286090001064,
    1.0011093650000475,
    1.0694060929999978
  ],
  "python_executable": "/home/chinmay395/coding/research_work/Prof-Hongyuan-Liu/hongyuan-liu-fhe/.venvs/concrete/bin/python",
  "working_directory": "/home/chinmay395/coding/research_work/Prof-Hongyuan-Liu/hongyuan-liu-fhe/examples/concrete-python/benchmark-06-30"
}
```

stderr:

```text
/home/chinmay395/coding/research_work/Prof-Hongyuan-Liu/hongyuan-liu-fhe/.venvs/concrete/lib/python3.10/site-packages/concrete/__init__.py:1: UserWarning: pkg_resources is deprecated as an API. See https://setuptools.pypa.io/en/latest/pkg_resources.html. The pkg_resources package is slated for removal as early as 2025-11-30. Refrain from using this package or pin to Setuptools<81.
  __import__("pkg_resources").declare_namespace(__name__)
```

## 2026-06-30T20:25:18.695531+00:00 | C_omp_thread_scaling | combo 1

Command:

```text
/home/chinmay395/coding/research_work/Prof-Hongyuan-Liu/hongyuan-liu-fhe/.venvs/concrete/bin/python /home/chinmay395/coding/research_work/Prof-Hongyuan-Liu/hongyuan-liu-fhe/examples/concrete-python/benchmark-06-30/runtime_worker.py --experiment-name C_omp_thread_scaling --workload nonlinear --width 32 --inputset-samples 20 --runs 5 --warmups 2 --loop-parallelize 1 --dataflow-parallelize 0 --use-gpu 0 --output-json /home/chinmay395/coding/research_work/Prof-Hongyuan-Liu/hongyuan-liu-fhe/examples/concrete-python/benchmark-06-30/results/C_omp_thread_scaling/raw_json/combo_001.json
```

Environment variables set:

```text
OMP_NUM_THREADS=2
```

Return code: 0

stdout:

```text
{
  "timestamp": "2026-06-30T20:25:18.480881+00:00",
  "experiment_name": "C_omp_thread_scaling",
  "workload": "nonlinear",
  "width": 32,
  "inputset_samples": 20,
  "runs": 5,
  "warmups": 2,
  "loop_parallelize": true,
  "dataflow_parallelize": false,
  "use_gpu": false,
  "OMP_NUM_THREADS": "2",
  "SDFG_NUM_THREADS": null,
  "SDFG_NUM_GPUS": null,
  "SDFG_DEVICE_TO_CORE_RATIO": null,
  "compile_seconds": 0.19582754299972294,
  "keygen_seconds": 0.9149325449998287,
  "run_mean_seconds": 0.5930976734000979,
  "run_median_seconds": 0.5962347029999364,
  "run_min_seconds": 0.5705085330000657,
  "run_max_seconds": 0.6181116299999303,
  "run_all_seconds": [
    0.5962347029999364,
    0.6011472260001938,
    0.6181116299999303,
    0.5705085330000657,
    0.5794862750003631
  ],
  "python_executable": "/home/chinmay395/coding/research_work/Prof-Hongyuan-Liu/hongyuan-liu-fhe/.venvs/concrete/bin/python",
  "working_directory": "/home/chinmay395/coding/research_work/Prof-Hongyuan-Liu/hongyuan-liu-fhe/examples/concrete-python/benchmark-06-30"
}
```

stderr:

```text
/home/chinmay395/coding/research_work/Prof-Hongyuan-Liu/hongyuan-liu-fhe/.venvs/concrete/lib/python3.10/site-packages/concrete/__init__.py:1: UserWarning: pkg_resources is deprecated as an API. See https://setuptools.pypa.io/en/latest/pkg_resources.html. The pkg_resources package is slated for removal as early as 2025-11-30. Refrain from using this package or pin to Setuptools<81.
  __import__("pkg_resources").declare_namespace(__name__)
```

## 2026-06-30T20:25:25.581312+00:00 | C_omp_thread_scaling | combo 2

Command:

```text
/home/chinmay395/coding/research_work/Prof-Hongyuan-Liu/hongyuan-liu-fhe/.venvs/concrete/bin/python /home/chinmay395/coding/research_work/Prof-Hongyuan-Liu/hongyuan-liu-fhe/examples/concrete-python/benchmark-06-30/runtime_worker.py --experiment-name C_omp_thread_scaling --workload nonlinear --width 32 --inputset-samples 20 --runs 5 --warmups 2 --loop-parallelize 1 --dataflow-parallelize 0 --use-gpu 0 --output-json /home/chinmay395/coding/research_work/Prof-Hongyuan-Liu/hongyuan-liu-fhe/examples/concrete-python/benchmark-06-30/results/C_omp_thread_scaling/raw_json/combo_002.json
```

Environment variables set:

```text
OMP_NUM_THREADS=4
```

Return code: 0

stdout:

```text
{
  "timestamp": "2026-06-30T20:25:25.251842+00:00",
  "experiment_name": "C_omp_thread_scaling",
  "workload": "nonlinear",
  "width": 32,
  "inputset_samples": 20,
  "runs": 5,
  "warmups": 2,
  "loop_parallelize": true,
  "dataflow_parallelize": false,
  "use_gpu": false,
  "OMP_NUM_THREADS": "4",
  "SDFG_NUM_THREADS": null,
  "SDFG_NUM_GPUS": null,
  "SDFG_DEVICE_TO_CORE_RATIO": null,
  "compile_seconds": 0.21321005300023899,
  "keygen_seconds": 0.8250426709996646,
  "run_mean_seconds": 0.45316306699996856,
  "run_median_seconds": 0.43472595899993394,
  "run_min_seconds": 0.39670595200004755,
  "run_max_seconds": 0.5847200299999713,
  "run_all_seconds": [
    0.40822442699982275,
    0.39670595200004755,
    0.43472595899993394,
    0.44143896700006735,
    0.5847200299999713
  ],
  "python_executable": "/home/chinmay395/coding/research_work/Prof-Hongyuan-Liu/hongyuan-liu-fhe/.venvs/concrete/bin/python",
  "working_directory": "/home/chinmay395/coding/research_work/Prof-Hongyuan-Liu/hongyuan-liu-fhe/examples/concrete-python/benchmark-06-30"
}
```

stderr:

```text
/home/chinmay395/coding/research_work/Prof-Hongyuan-Liu/hongyuan-liu-fhe/.venvs/concrete/lib/python3.10/site-packages/concrete/__init__.py:1: UserWarning: pkg_resources is deprecated as an API. See https://setuptools.pypa.io/en/latest/pkg_resources.html. The pkg_resources package is slated for removal as early as 2025-11-30. Refrain from using this package or pin to Setuptools<81.
  __import__("pkg_resources").declare_namespace(__name__)
```

## 2026-06-30T20:25:32.134681+00:00 | C_omp_thread_scaling | combo 3

Command:

```text
/home/chinmay395/coding/research_work/Prof-Hongyuan-Liu/hongyuan-liu-fhe/.venvs/concrete/bin/python /home/chinmay395/coding/research_work/Prof-Hongyuan-Liu/hongyuan-liu-fhe/examples/concrete-python/benchmark-06-30/runtime_worker.py --experiment-name C_omp_thread_scaling --workload nonlinear --width 32 --inputset-samples 20 --runs 5 --warmups 2 --loop-parallelize 1 --dataflow-parallelize 0 --use-gpu 0 --output-json /home/chinmay395/coding/research_work/Prof-Hongyuan-Liu/hongyuan-liu-fhe/examples/concrete-python/benchmark-06-30/results/C_omp_thread_scaling/raw_json/combo_003.json
```

Environment variables set:

```text
OMP_NUM_THREADS=8
```

Return code: 0

stdout:

```text
{
  "timestamp": "2026-06-30T20:25:31.874851+00:00",
  "experiment_name": "C_omp_thread_scaling",
  "workload": "nonlinear",
  "width": 32,
  "inputset_samples": 20,
  "runs": 5,
  "warmups": 2,
  "loop_parallelize": true,
  "dataflow_parallelize": false,
  "use_gpu": false,
  "OMP_NUM_THREADS": "8",
  "SDFG_NUM_THREADS": null,
  "SDFG_NUM_GPUS": null,
  "SDFG_DEVICE_TO_CORE_RATIO": null,
  "compile_seconds": 0.1990889930002595,
  "keygen_seconds": 0.7928671939998821,
  "run_mean_seconds": 0.4191128760000538,
  "run_median_seconds": 0.4132269740002812,
  "run_min_seconds": 0.36214241599964225,
  "run_max_seconds": 0.48794029800001226,
  "run_all_seconds": [
    0.4588350670001091,
    0.36214241599964225,
    0.48794029800001226,
    0.4132269740002812,
    0.3734196250002242
  ],
  "python_executable": "/home/chinmay395/coding/research_work/Prof-Hongyuan-Liu/hongyuan-liu-fhe/.venvs/concrete/bin/python",
  "working_directory": "/home/chinmay395/coding/research_work/Prof-Hongyuan-Liu/hongyuan-liu-fhe/examples/concrete-python/benchmark-06-30"
}
```

stderr:

```text
/home/chinmay395/coding/research_work/Prof-Hongyuan-Liu/hongyuan-liu-fhe/.venvs/concrete/lib/python3.10/site-packages/concrete/__init__.py:1: UserWarning: pkg_resources is deprecated as an API. See https://setuptools.pypa.io/en/latest/pkg_resources.html. The pkg_resources package is slated for removal as early as 2025-11-30. Refrain from using this package or pin to Setuptools<81.
  __import__("pkg_resources").declare_namespace(__name__)
```

## 2026-06-30T20:25:43.419267+00:00 | D_loop_parallelize | combo 0

Command:

```text
/home/chinmay395/coding/research_work/Prof-Hongyuan-Liu/hongyuan-liu-fhe/.venvs/concrete/bin/python /home/chinmay395/coding/research_work/Prof-Hongyuan-Liu/hongyuan-liu-fhe/examples/concrete-python/benchmark-06-30/runtime_worker.py --experiment-name D_loop_parallelize --workload nonlinear --width 32 --inputset-samples 20 --runs 5 --warmups 2 --loop-parallelize 0 --dataflow-parallelize 0 --use-gpu 0 --output-json /home/chinmay395/coding/research_work/Prof-Hongyuan-Liu/hongyuan-liu-fhe/examples/concrete-python/benchmark-06-30/results/D_loop_parallelize/raw_json/combo_000.json
```

Environment variables set:

```text
OMP_NUM_THREADS=4
```

Return code: 0

stdout:

```text
{
  "timestamp": "2026-06-30T20:25:43.144161+00:00",
  "experiment_name": "D_loop_parallelize",
  "workload": "nonlinear",
  "width": 32,
  "inputset_samples": 20,
  "runs": 5,
  "warmups": 2,
  "loop_parallelize": false,
  "dataflow_parallelize": false,
  "use_gpu": false,
  "OMP_NUM_THREADS": "4",
  "SDFG_NUM_THREADS": null,
  "SDFG_NUM_GPUS": null,
  "SDFG_DEVICE_TO_CORE_RATIO": null,
  "compile_seconds": 0.19312007899998207,
  "keygen_seconds": 0.9403036349999638,
  "run_mean_seconds": 1.0926677318000657,
  "run_median_seconds": 1.0619417259999864,
  "run_min_seconds": 0.9643471260001206,
  "run_max_seconds": 1.323416582000391,
  "run_all_seconds": [
    1.0619417259999864,
    1.323416582000391,
    1.093601409999792,
    1.0200318150000385,
    0.9643471260001206
  ],
  "python_executable": "/home/chinmay395/coding/research_work/Prof-Hongyuan-Liu/hongyuan-liu-fhe/.venvs/concrete/bin/python",
  "working_directory": "/home/chinmay395/coding/research_work/Prof-Hongyuan-Liu/hongyuan-liu-fhe/examples/concrete-python/benchmark-06-30"
}
```

stderr:

```text
/home/chinmay395/coding/research_work/Prof-Hongyuan-Liu/hongyuan-liu-fhe/.venvs/concrete/lib/python3.10/site-packages/concrete/__init__.py:1: UserWarning: pkg_resources is deprecated as an API. See https://setuptools.pypa.io/en/latest/pkg_resources.html. The pkg_resources package is slated for removal as early as 2025-11-30. Refrain from using this package or pin to Setuptools<81.
  __import__("pkg_resources").declare_namespace(__name__)
```

## 2026-06-30T20:25:49.549716+00:00 | D_loop_parallelize | combo 1

Command:

```text
/home/chinmay395/coding/research_work/Prof-Hongyuan-Liu/hongyuan-liu-fhe/.venvs/concrete/bin/python /home/chinmay395/coding/research_work/Prof-Hongyuan-Liu/hongyuan-liu-fhe/examples/concrete-python/benchmark-06-30/runtime_worker.py --experiment-name D_loop_parallelize --workload nonlinear --width 32 --inputset-samples 20 --runs 5 --warmups 2 --loop-parallelize 1 --dataflow-parallelize 0 --use-gpu 0 --output-json /home/chinmay395/coding/research_work/Prof-Hongyuan-Liu/hongyuan-liu-fhe/examples/concrete-python/benchmark-06-30/results/D_loop_parallelize/raw_json/combo_001.json
```

Environment variables set:

```text
OMP_NUM_THREADS=4
```

Return code: 0

stdout:

```text
{
  "timestamp": "2026-06-30T20:25:49.325495+00:00",
  "experiment_name": "D_loop_parallelize",
  "workload": "nonlinear",
  "width": 32,
  "inputset_samples": 20,
  "runs": 5,
  "warmups": 2,
  "loop_parallelize": true,
  "dataflow_parallelize": false,
  "use_gpu": false,
  "OMP_NUM_THREADS": "4",
  "SDFG_NUM_THREADS": null,
  "SDFG_NUM_GPUS": null,
  "SDFG_DEVICE_TO_CORE_RATIO": null,
  "compile_seconds": 0.2138655240000844,
  "keygen_seconds": 0.8007781299997987,
  "run_mean_seconds": 0.3653177057999528,
  "run_median_seconds": 0.3514866579998852,
  "run_min_seconds": 0.3384063779999451,
  "run_max_seconds": 0.43290097599992805,
  "run_all_seconds": [
    0.3514866579998852,
    0.3384063779999451,
    0.43290097599992805,
    0.3406111780000174,
    0.36318333899998834
  ],
  "python_executable": "/home/chinmay395/coding/research_work/Prof-Hongyuan-Liu/hongyuan-liu-fhe/.venvs/concrete/bin/python",
  "working_directory": "/home/chinmay395/coding/research_work/Prof-Hongyuan-Liu/hongyuan-liu-fhe/examples/concrete-python/benchmark-06-30"
}
```

stderr:

```text
/home/chinmay395/coding/research_work/Prof-Hongyuan-Liu/hongyuan-liu-fhe/.venvs/concrete/lib/python3.10/site-packages/concrete/__init__.py:1: UserWarning: pkg_resources is deprecated as an API. See https://setuptools.pypa.io/en/latest/pkg_resources.html. The pkg_resources package is slated for removal as early as 2025-11-30. Refrain from using this package or pin to Setuptools<81.
  __import__("pkg_resources").declare_namespace(__name__)
```

## 2026-06-30T20:25:56.039074+00:00 | E_dataflow_parallelize | combo 0

Command:

```text
/home/chinmay395/coding/research_work/Prof-Hongyuan-Liu/hongyuan-liu-fhe/.venvs/concrete/bin/python /home/chinmay395/coding/research_work/Prof-Hongyuan-Liu/hongyuan-liu-fhe/examples/concrete-python/benchmark-06-30/runtime_worker.py --experiment-name E_dataflow_parallelize --workload independent --width 16 --inputset-samples 20 --runs 5 --warmups 2 --loop-parallelize 1 --dataflow-parallelize 0 --use-gpu 0 --output-json /home/chinmay395/coding/research_work/Prof-Hongyuan-Liu/hongyuan-liu-fhe/examples/concrete-python/benchmark-06-30/results/E_dataflow_parallelize/raw_json/combo_000.json
```

Environment variables set:

```text
OMP_NUM_THREADS=4
```

Return code: 0

stdout:

```text
{
  "timestamp": "2026-06-30T20:25:55.789619+00:00",
  "experiment_name": "E_dataflow_parallelize",
  "workload": "independent",
  "width": 16,
  "inputset_samples": 20,
  "runs": 5,
  "warmups": 2,
  "loop_parallelize": true,
  "dataflow_parallelize": false,
  "use_gpu": false,
  "OMP_NUM_THREADS": "4",
  "SDFG_NUM_THREADS": null,
  "SDFG_NUM_GPUS": null,
  "SDFG_DEVICE_TO_CORE_RATIO": null,
  "compile_seconds": 0.24607017399966935,
  "keygen_seconds": 0.8984909969999535,
  "run_mean_seconds": 0.4152999608000755,
  "run_median_seconds": 0.4061568349998197,
  "run_min_seconds": 0.3568824480003059,
  "run_max_seconds": 0.5009986640002353,
  "run_all_seconds": [
    0.3568824480003059,
    0.370485072000065,
    0.5009986640002353,
    0.44197678499995163,
    0.4061568349998197
  ],
  "python_executable": "/home/chinmay395/coding/research_work/Prof-Hongyuan-Liu/hongyuan-liu-fhe/.venvs/concrete/bin/python",
  "working_directory": "/home/chinmay395/coding/research_work/Prof-Hongyuan-Liu/hongyuan-liu-fhe/examples/concrete-python/benchmark-06-30"
}
```

stderr:

```text
/home/chinmay395/coding/research_work/Prof-Hongyuan-Liu/hongyuan-liu-fhe/.venvs/concrete/lib/python3.10/site-packages/concrete/__init__.py:1: UserWarning: pkg_resources is deprecated as an API. See https://setuptools.pypa.io/en/latest/pkg_resources.html. The pkg_resources package is slated for removal as early as 2025-11-30. Refrain from using this package or pin to Setuptools<81.
  __import__("pkg_resources").declare_namespace(__name__)
```

## 2026-06-30T20:26:09.906190+00:00 | E_dataflow_parallelize | combo 1

Command:

```text
/home/chinmay395/coding/research_work/Prof-Hongyuan-Liu/hongyuan-liu-fhe/.venvs/concrete/bin/python /home/chinmay395/coding/research_work/Prof-Hongyuan-Liu/hongyuan-liu-fhe/examples/concrete-python/benchmark-06-30/runtime_worker.py --experiment-name E_dataflow_parallelize --workload independent --width 16 --inputset-samples 20 --runs 5 --warmups 2 --loop-parallelize 1 --dataflow-parallelize 1 --use-gpu 0 --output-json /home/chinmay395/coding/research_work/Prof-Hongyuan-Liu/hongyuan-liu-fhe/examples/concrete-python/benchmark-06-30/results/E_dataflow_parallelize/raw_json/combo_001.json
```

Environment variables set:

```text
OMP_NUM_THREADS=4
```

Return code: 0

stdout:

```text
{
  "timestamp": "2026-06-30T20:26:09.624681+00:00",
  "experiment_name": "E_dataflow_parallelize",
  "workload": "independent",
  "width": 16,
  "inputset_samples": 20,
  "runs": 5,
  "warmups": 2,
  "loop_parallelize": true,
  "dataflow_parallelize": true,
  "use_gpu": false,
  "OMP_NUM_THREADS": "4",
  "SDFG_NUM_THREADS": null,
  "SDFG_NUM_GPUS": null,
  "SDFG_DEVICE_TO_CORE_RATIO": null,
  "compile_seconds": 0.40542433700011316,
  "keygen_seconds": 0.9077975269997296,
  "run_mean_seconds": 1.487406892600029,
  "run_median_seconds": 1.5004709869999715,
  "run_min_seconds": 1.312762620000285,
  "run_max_seconds": 1.67769489300008,
  "run_all_seconds": [
    1.6165942299999188,
    1.312762620000285,
    1.5004709869999715,
    1.3295117329998902,
    1.67769489300008
  ],
  "python_executable": "/home/chinmay395/coding/research_work/Prof-Hongyuan-Liu/hongyuan-liu-fhe/.venvs/concrete/bin/python",
  "working_directory": "/home/chinmay395/coding/research_work/Prof-Hongyuan-Liu/hongyuan-liu-fhe/examples/concrete-python/benchmark-06-30"
}
```

stderr:

```text
/home/chinmay395/coding/research_work/Prof-Hongyuan-Liu/hongyuan-liu-fhe/.venvs/concrete/lib/python3.10/site-packages/concrete/__init__.py:1: UserWarning: pkg_resources is deprecated as an API. See https://setuptools.pypa.io/en/latest/pkg_resources.html. The pkg_resources package is slated for removal as early as 2025-11-30. Refrain from using this package or pin to Setuptools<81.
  __import__("pkg_resources").declare_namespace(__name__)
```
