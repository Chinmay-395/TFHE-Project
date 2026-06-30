===================================
Points to work on in coding experiements:-
===================================
Your current CPU-only experiments cannot measure real GPU BSK/L2/SM behavior because your machine does not have CUDA.

But they can still teach you the first half: - Which Concrete programs create PBS-heavy workloads? - How does vector width affect parallelism? - How does OMP_NUM_THREADS affect CPU execution? - Does loop_parallelize help? - Does dataflow_parallelize help?
