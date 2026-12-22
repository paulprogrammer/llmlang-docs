# Rosetta Dataset

Comparing a new programming language against established ecosystems requires identical workloads, not synthetic micro-benchmarks. This directory houses the `llmlang` Rosetta dataset: a collection of complete, runnable example services implemented equivalently across six languages.

## Target Languages

Every service in the Rosetta dataset provides an equivalent implementation in each of the following directories:

| Directory | Language / Runtime |
| --- | --- |
| `llmlang/` | `llmlang` (`1.x`) |
| `go/` | Go |
| `python/` | Python 3 |
| `nodejs/` | Node.js |
| `csharp/` | C# (.NET) |
| `java/` | Java |

## Directory Structure

Each service lives in its own numbered or slugged directory under `rosetta/` (for example, `rosetta/01-health-echo/` or `rosetta/invoice-ledger/`), structured identically to [TEMPLATE/](./TEMPLATE/README.md):

```text
rosetta/
├── README.md
├── TEMPLATE/
│   ├── README.md      # Service specification, endpoints/CLI contract, and acceptance criteria
│   ├── spec/          # Shared OpenAPI specs, JSON schemas, SQL schemas, and test vectors
│   ├── llmlang/       # llmlang implementation
│   ├── go/            # Go implementation
│   ├── python/        # Python implementation
│   ├── nodejs/        # Node.js implementation
│   ├── csharp/        # C# implementation
│   └── java/          # Java implementation
└── <service-name>/
    └── ...
```

## Equivalence Contract

To keep cross-language comparisons fair and reproducible, every implementation of a Rosetta service must satisfy the same behavioral contract:

- **Identical External Interface**: Same HTTP routes, status codes, headers, JSON payload shapes, CLI flags, and exit codes defined in the service's `README.md` and `spec/`.
- **Explicit Error Semantics**: Invalid inputs, missing records, and internal failures return the exact status codes and error structures specified in `spec/`. Never swallow exceptions or return success with empty data.
- **Idiomatic Per Language**: Write each implementation the way a competent engineer in that language would ship it. Avoid artificial transliteration that penalizes one language to flatter another.
- **Self-Contained Build & Run**: Each language directory must include its own manifest (`go.mod`, `pyproject.toml`, `package.json`, `*.csproj`, `pom.xml`/`build.gradle`, etc.) and concise build/run instructions so it can be verified independently.
- **Shared Verification**: Every implementation must pass the shared contract test vectors in `spec/`.

## Adding a New Service

1. Copy `rosetta/TEMPLATE/` to `rosetta/<service-name>/`.
2. Fill in `<service-name>/README.md` with the problem statement, external contract, and verification steps.
3. Add shared schemas and test vectors under `<service-name>/spec/`.
4. Implement the service in `llmlang/`, `go/`, `python/`, `nodejs/`, `csharp/`, and `java/`.
5. Verify all six implementations against the shared test vectors and register the service in the catalog table below.

## Service Catalog

| Service | Description | Languages |
| --- | --- | --- |
| [01-hello-world](./01-hello-world/README.md) | Minimal CLI baseline verifying build, stdout (`Hello, world!\n`), empty stderr, and exit code `0`. | `llmlang`, `go`, `python`, `nodejs`, `csharp`, `java` |
| [02-sqlite-ledger](./02-sqlite-ledger/README.md) | Deterministic SQLite stress and order-settlement ledger (200 accounts, 10,000 orders, batched writes, risk/pricing logic, analytical SQL). | `llmlang`, `go`, `python`, `nodejs`, `csharp`, `java` |
| [03-httpbin](./03-httpbin/README.md) | `httpbin`-style HTTP inspection server and 12-request client suite tested over ephemeral userspace ports. | `llmlang`, `go`, `python`, `nodejs`, `csharp`, `java` |
| [04-money-precision](./04-money-precision/README.md) | Financial reconciliation across 10,000 credits and debits contrasting IEEE 754 float drift against `llmlang`'s built-in `money` type. | `llmlang`, `go`, `python`, `nodejs`, `csharp`, `java` |
| [05-order-fsm](./05-order-fsm/README.md) | Order fulfillment and payment FSM operating over 10,000 shapes/structs (120,000 event dispatches with guards, retries, and ledger side effects). | `llmlang`, `go`, `python`, `nodejs`, `csharp`, `java` |
| [06-parallel-shards](./06-parallel-shards/README.md) | Multithreaded 8-shard risk-and-pricing workflow (800,000 items) comparing lock-free structured concurrency (`fan`), mutex efficiency, and compactness. | `llmlang`, `go`, `python`, `nodejs`, `csharp`, `java` |
| [07-quantum-sim](./07-quantum-sim/README.md) | 3-qubit statevector quantum simulator (`X`, `Z`, `H`, `S`, `CNOT`, `Toffoli`) verifying GHZ, interference, and phase entanglement. | `llmlang`, `go`, `python`, `nodejs`, `csharp`, `java` |
| [08-bounded-channel](./08-bounded-channel/README.md) | 3-stage concurrent producer-transformer-consumer pipeline over typed bounded FIFO channels (cap 16, 5,000 items). | `llmlang`, `go`, `python`, `nodejs`, `csharp`, `java` |
| [09-auth-guards](./09-auth-guards/README.md) | Composable HTTP authentication and role-authorization guards (`M "guard"`) with RFC 9457 `application/problem+json` denials. | `llmlang`, `go`, `python`, `nodejs`, `csharp`, `java` |

Run every Rosetta suite, standalone example compile check, and relative markdown link check in one command:

```bash
./rosetta/run_all.sh
```
