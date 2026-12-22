# 07-quantum-sim

A 3-qubit statevector quantum computer simulator across all six Rosetta languages, implementing 8 complex IEEE 754 `f64` basis amplitudes (`|000>` through `|111>`, `q0` as MSB) and a 6-gate subset (`X`, `Z`, `H`, `S`, `CNOT`, `Toffoli`).

## Circuits Verified

1. **GHZ State** (`H q0 -> CNOT q0,q1 -> CNOT q1,q2`): Produces `(|000> + |111>) / sqrt(2)` (`P = 0.5000` each).
2. **Interference + Toffoli** (`H q0 -> Z q0 -> H q0 -> X q1 -> CCNOT q0,q1,q2`): Proves `H-Z-H = X` interference and 3-qubit controlled flip to `|111>` (`P = 1.0000`).
3. **Phase Entanglement** (`H q0 -> S q0 -> CNOT q0,q2`): Produces `(|000> + i|101>) / sqrt(2)` with complex imaginary amplitude on `|101>`.

All amplitudes and probabilities are printed rounded to 4 decimal places for byte-for-byte cross-language comparison against [spec/expected_stdout.txt](./spec/expected_stdout.txt).

## Verification

```bash
./spec/test.sh
```
