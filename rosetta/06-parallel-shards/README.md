# 06-parallel-shards

A multithreaded 8-shard risk-and-pricing aggregation workflow processing **800,000** transactions (**100,000** loop iterations per shard across **8** concurrent workers). Designed to compare thread safety, mutex/synchronization efficiency, runtime speed, and language compactness across all six Rosetta languages.

## Workload Specification

- **Shards**: `8` concurrent shards (`s = 0..7`), each executing `100,000` iterations (`i = 0..99999`), for `800,000` total transactions.
- **Per-Transaction Computation** (`tx = s * 100000 + i`):
  - `base = 100 + ((tx * 73 + 19) % 9900)`
  - `risk = (tx * 31 + 7) % 100`
  - `tier = tx % 3`: `0` -> `disc = base * 10 / 100`, `1` -> `disc = base * 5 / 100`, `2` -> `disc = 0`
  - `discounted = base - disc`
  - Risk adjustment:
    - `risk >= 80`: `net = discounted - (discounted * 4 / 100 + 15)`
    - `50 <= risk < 80`: `net = discounted - (discounted * 2 / 100 + 5)`
    - `risk < 50`: `net = discounted - 2`
- **Aggregation**: Sum `net` across all 8 shards (`total_net`) and count processed transactions (`800000`).
- **Concurrency Model Per Language**:
  - `llmlang`: Explicit bounded parallel map-reduce (`fan 8 8 s ...`) over the pull-based compute pool with deterministic ordered reduction, zero user-space mutexes, and compile-time concurrency guards (`E016`, `E031`, `E032`).
  - Go: 8 goroutines + `sync.Mutex` + `sync.WaitGroup`.
  - Python: 8 `ThreadPoolExecutor` workers + `threading.Lock`.
  - Node.js: 8 `worker_threads` + `SharedArrayBuffer` + `Atomics.add`.
  - C#: 8 `Task.Run` workers + `lock` mutex.
  - Java: 8 `ExecutorService` workers + `ReentrantLock`.
- **Stdout**: `shards=8 items=800000 total_net=<N>\n`

## Verification

```bash
./spec/test.sh
```
