# 08-bounded-channel

A 3-stage concurrent producer-transformer-consumer pipeline connected by two typed bounded FIFO channels (capacity `16`) processing `5,000` structured messages with backpressure and clean close-and-drain semantics across all six Rosetta languages.

## Pipeline Contract

- **Stage 1 (Producer)**: Emits `5,000` `Job(seq, amount)` items for `seq = 1..5000`, where `amount = 100 + ((seq * 37) % 900)`, into bounded channel `q1` (capacity `16`), then closes `q1`.
- **Stage 2 (Transformer)**: Reads `Job` items from `q1` until closed and drained. Computes `net = amount - (amount * 5 / 100)` when `seq % 2 == 0`, else `net = amount + 10`. Sends `Result(seq, net)` into bounded channel `q2` (capacity `16`), then closes `q2`.
- **Stage 3 (Consumer)**: Reads `Result` items from `q2` until closed and drained, summing `count`, `sum_seq`, and `sum_net`.
- **Concurrency Primitives**:
  - `llmlang`: `par 3 3`, `chan Job 16`, `chan Result 16`, `csend`, `crecv`, `cclose`, `410` close-and-drain.
  - Go: 3 goroutines + `make(chan ..., 16)` + `close()`.
  - Python: `ThreadPoolExecutor(3)` + `queue.Queue(maxsize=16)`.
  - Node.js: 3 concurrent async tasks + 16-slot `BoundedChannel` with backpressure.
  - C#: 3 `Task.Run` stages + `System.Threading.Channels.Channel.CreateBounded<T>(16)`.
  - Java: 3-thread `ExecutorService` + `ArrayBlockingQueue<>(16)`.

## Verification

```bash
./spec/test.sh
```
