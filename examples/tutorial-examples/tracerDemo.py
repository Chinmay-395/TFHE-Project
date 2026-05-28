from concrete import fhe
@fhe.compiler({"x": "encrypted"})
def f(x):
    return (x + 3) * (x - 1) % 16


# inputset = range(10)

# # 3. Compile the circuit
# circuit = f.compile(inputset)

# # 4. Execute with a test value
# result = circuit.run(3)
# print(f"Result for input 3: {result}")
f.print_graph()