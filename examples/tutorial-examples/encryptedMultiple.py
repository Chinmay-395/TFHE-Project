from concrete import fhe

# 1. Define the function
@fhe.compiler({"x": "encrypted", "y": "encrypted"})
def g(x, y):
    return x * y

# 2. Provide ONE inputset of PAIRS
inputset = [(i, j) for i in range(4) for j in range(4)]

# 3. Compile the circuit
circuit = g.compile(inputset)

# 4. Generate keys
circuit.keygen()

# 5. Encrypt BOTH inputs
x_enc, y_enc = circuit.encrypt(3, 3)

# 6. Run encrypted computation with BOTH encrypted inputs
result_enc = circuit.run(x_enc, y_enc)

# 7. Decrypt result
result = circuit.decrypt(result_enc)

print(f"Result for inputs 3 and 3: {result}")

print("--- Computation Graph ---")
print(circuit.graph)

print("--- Circuit ---")
print(circuit)