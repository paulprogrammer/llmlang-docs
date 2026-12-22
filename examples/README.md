# llmlang Standalone Examples

These `.llm` programs demonstrate individual `llmlang` language features without external service dependencies. For complete multi-language service implementations, see [rosetta/](../rosetta/README.md).

## Running an Example

With `llm-clang` on your `PATH` (see [docs/setup.md](../docs/setup.md)):

```bash
llm-clang examples/hello.llm -o hello_bin
./hello_bin
```

## Example Index

| File | Focus |
| --- | --- |
| [hello.llm](./hello.llm) | Minimal `main` returning an exit code (`42`). |
| [greet.llm](./greet.llm) | Basic `stdin` and `stdout` interaction via `I io`. |
| [env_access.llm](./env_access.llm) | Reading environment variables with `env`. |
| [factorial.llm](./factorial.llm) | Recursive function using branching (`?`), borrow (`$`), and move (`>`). |
| [soa_vector.llm](./soa_vector.llm) | Struct-of-Arrays (`#`) allocation (`N`), field write (`S`), and read (`G`). |
| [polymorphism.llm](./polymorphism.llm) | Structural duck typing and call-site monomorphization with expansion (`` ` ``). |
| [functional_test.llm](./functional_test.llm) | Functional pipelines (`map`, `flt`) over SoA shapes. |
| [string_utils.llm](./string_utils.llm) | String manipulation and regex matching (`sr`). |
| [json_test.llm](./json_test.llm) | Serializing and deserializing SoA data with JSON primitives. |
| [test_trap.llm](./test_trap.llm) | Catching panics (`!`) with a trap (`^`). |
| [panic_test.llm](./panic_test.llm) | Uncaught panic unwinding behavior. |
| [fault_tolerance.llm](./fault_tolerance.llm) | Recovering from runtime errors in a helper call. |
| [fault_tolerance_loop.llm](./fault_tolerance_loop.llm) | Isolating per-iteration failures inside a loop. |
| [parallel_bench.llm](./parallel_bench.llm) | Explicit structured concurrency using `par` (bounded fan-out/fan-in). |
| [money_precision.llm](./money_precision.llm) | Exact 4-decimal fixed-point `money` arithmetic across 10,000 credits and 10,000 debits without IEEE 754 float drift. |
| [quantum_sim.llm](./quantum_sim.llm) | 3-qubit statevector quantum simulator (`StateVec` SoA `f64` amplitudes) with `X`, `Z`, `H`, `S`, `CNOT`, and `Toffoli` gates. |
