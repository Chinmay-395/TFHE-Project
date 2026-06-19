from concrete import fhe

@fhe.compiler({"x": "encrypted"})
def f(x):
    return x ** 2 + 1

circuit = f.compile(inputset=range(8))
circuit.keygen()
x_enc = circuit.encrypt(7)
result_enc = circuit.run(x_enc)
result = circuit.decrypt(result_enc)
print(result)
