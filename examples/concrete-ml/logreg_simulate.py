from sklearn.datasets import make_classification
from sklearn.model_selection import train_test_split
from concrete.ml.sklearn import LogisticRegression


X, y = make_classification(
    n_samples=60,
    n_features=8,
    n_informative=4,
    n_redundant=0,
    random_state=42,
)

X_train, X_test, y_train, y_test = train_test_split(
    X,
    y,
    test_size=0.2,
    random_state=42,
)

model = LogisticRegression(n_bits=4)
model.fit(X_train, y_train)

print("Compiling Concrete-ML model...")
model.compile(X_train)

clear_pred = model.predict(X_test)
sim_pred = model.predict(X_test, fhe="simulate")

print("Clear prediction:   ", clear_pred[:5])
print("FHE simulation pred:", sim_pred[:5])
print("Concrete-ML simulation demo OK")
