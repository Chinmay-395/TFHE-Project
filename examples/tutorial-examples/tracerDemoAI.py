from concrete import fhe

# 1. Define the function
@fhe.compiler({"x": "encrypted"})
def my_function(x):
    return (x + 3) * (x - 1) % 16

# 2. Provide an inputset
inputset = range(10)

# 3. Compile the circuit
circuit = my_function.compile(inputset)

# 4. Generate keys
circuit.keygen()

# 5. Encrypt input
x_enc = circuit.encrypt(3)

# 6. Run encrypted computation
result_enc = circuit.run(x_enc)

# 7. Decrypt result
result = circuit.decrypt(result_enc)

print(f"Result for input 3: {result}")

print("--- Computation Graph ---")
print(circuit.graph)
print("--- Computation Graph 2---")
print(circuit)