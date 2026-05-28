from concrete import fhe


@fhe.compiler({"x": "encrypted", "y": "encrypted"})
def add(x, y):
    return x + y


inputset = [
    (0, 0),
    (1, 2),
    (2, 3),
    (4, 5),
    (7, 7),
]

print("Compiling Concrete-Python circuit...")
circuit = add.compile(inputset)

print("Generating keys...")
circuit.keygen()

print("Encrypting, running, and decrypting...")
enc_x, enc_y = circuit.encrypt(2, 6)
enc_result = circuit.run(enc_x, enc_y)
result = circuit.decrypt(enc_result)

print("2 + 6 =", result)
assert result == 8

print("Concrete-Python demo OK")
