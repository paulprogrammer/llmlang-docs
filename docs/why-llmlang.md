# Why llmlang?

Mainstream programming languages were designed for human eyes, human keyboards, and decades of backward compatibility. When an LLM or coding agent generates and maintains production software in Python, Go, Node.js, C#, Java, or Rust, every compromise made for human comfort turns into extra tokens, structural ambiguity, and avoidable repair loops.

`llmlang` takes a different premise: design the language, compiler diagnostics, and editing toolchain specifically for agents writing compiled, native services.

## 1. Lower Token Cost and Higher Signal Density

In conventional languages, a large share of every file is ceremony: import blocks, curly braces, semicolons, operator precedence parentheses, visibility modifiers, DTO boilerplate, and framework wiring. Every extra token costs money, increases latency, and crowds domain requirements out of the context window.

`llmlang` uses a prefix-arity AST (`+ 1 2`, `add 10 20`) with single-character operators and short keywords. There are no semicolons, no brace matching bugs, and no precedence ambiguity. An HTTP router with dynamic path parameters, typed handlers, and a 404 fallback takes roughly a dozen lines. The core language specification ([LLM_SPEC.md](../LLM_SPEC.md)) fits inside a single prompt, with HTTP, database, and concurrency rules in [separate parts](./spec/) loaded only when needed, leaving the rest of the context window for schemas, business rules, and tests.

## 2. Fewer Degrees of Freedom Mean Fewer Hallucinations

Most mainstream ecosystems offer too many ways to solve the same problem. A Python or Node.js service can choose from a dozen web frameworks, five ORM layers, three validation libraries, and multiple async models. Agents frequently mix incompatible idioms across files or hallucinate method signatures from older major versions in their training data.

`llmlang` constrains the design space on purpose:
- **One canonical syntax**: Exact-word uppercase keywords (`N`, `G`, `S`, `A`, `M`, `X`, `L`, `I`, `R`) and fixed-arity prefix calls leave little room for stylistic drift. Version 2.1 relaxed this slightly: `@N`, `$`, and `[ ]` are now optional in many positions, so the same call can be written more than one way.
- **Mandatory static types everywhere**: Every shape field, function parameter, and return value carries an explicit type (`int`, `money`, `f64`, `bool`, `str`, `bytes`, `json`, `handle`, `<Shape>`, or `chan:<T>`).
- **Explicit module contracts (`.llmi`)**: Cross-module calls resolve against structural interface files (`: fn arity -> ret p1:type ...`), catching signature mismatches at compile time (`E024`) instead of failing in production.
- **Built-in service primitives**: HTTP routing (`rt`), auth middleware (`M "guard"` / `M "deny"` with RFC 9457 denials), named SQL parameters (`:name`), and OpenTelemetry spans (`M "otel" "span"`) are part of the language and standard runtime rather than a rotating cast of third-party packages.

## 3. Deterministic Memory Safety Without Borrow-Checker Friction or GC Pauses

Choosing a target language for an agent usually forces an uncomfortable trade-off:
- **C and C++** deliver native speed, yet agents routinely introduce use-after-free bugs, leaks on early error paths, and undefined behavior.
- **Rust** prevents those bugs at compile time, yet complex lifetime annotations and async trait bounds often trap agents in multi-turn compiler fights.
- **Go, Java, C#, Python, and Node.js** remove manual memory management at the cost of runtime overhead, garbage-collection tail latency, and larger container footprints.

`llmlang` uses affine consume-once ownership (`>` move, `$` borrow) lowered through a Typed Ownership HIR pass into direct-header atomic reference counting and automatic LIFO drops. There is no garbage collector and no lifetime-annotation syntax to wrestle with. Early returns (`R`) and forced-unwind panics (`!` caught by `^` or HTTP task boundaries) release every live local and temporary cleanly.

When an agent violates ownership, types, or concurrency rules, the compiler emits structured diagnostics (`E000`-`E033` in `CODE (file:line): explanation` form, documented in [diagnostics.md](./diagnostics.md)). Because every error code has a frozen, actionable meaning under [STABILITY.md](../STABILITY.md), an agent can fix violations deterministically in one pass.

## 4. Native Performance Without `async`/`await` Coloring

Performance in `llmlang` comes from the data layout and runtime model rather than hand-tuned micro-optimizations:
- **Struct-of-Arrays (SoA) by default**: Declared shapes (`# Record ...`) allocate 64-byte-aligned columnar buffers built for LLVM auto-vectorization (`x86-64-v3` 256-bit AVX2 on x86_64 and NEON on aarch64).
- **Synchronous code over nonblocking I/O & explicit structured concurrency**: Each HTTP/HTTPS connection runs on a pinned per-carrier stackful coroutine over `epoll`/`kqueue`, while compute fan-out uses explicit, compiler-checked `par`, `fan`, `pmap`, and typed bounded FIFO channels (`chan:<T>`) with compile-time loop-fork (`E031`) and captured-Shape mutation (`E032`) guards. Agents write straight-line synchronous handlers without `async`/`await` function coloring or raw mutex deadlocks.
- **Pay-for-what-you-import linking**: Opt-in components (`pg`, `sqlite`, `duckdb`, `tls`, `crypto`, `fetch`, `jose`, `store`, `store_gcs`) link only when imported or implied by a literal driver name. Unused components add zero binary size and zero shared-library dependencies.

## 5. Business Logic Primitives Built In

A surprising number of real-world service bugs come from glue code around money, JSON, and SQL:
- **Exact fixed-point `money`**: Four-decimal fixed-point arithmetic (`💰+`, `💰-`, `💰*`, `💰/`) is a first-class type kept strictly separate from IEEE 754 `f64`, preventing floating-point rounding bugs in financial calculations.
- **Structured data and database helpers**: Row JSON serialization (`jpo`, `jpa`), validated JSON unpacking (`ju`), compile-time-checked named SQL parameters (`:name`, `E025`), row helpers (`db insert`, `db get`), and in-memory inner hash joins (`jn`) remove large swaths of repetitive mapping code.
- **Zero-boilerplate telemetry**: Tagging a function with `M "otel" "span_name"` instruments entry, exit, timing, and trace propagation automatically over an async exporter.

## 6. Editing and Testing Built for Agents (`llm-mcp`)

Text-based diff patching is fragile. Agents lose track of line numbers, corrupt indentation, or accidentally edit adjacent functions.

`llmlang` ships a standalone ~1 MB MCP server ([mcp-guide.md](./mcp-guide.md)) built on the compiler's own parser and semantic verifier:
- **AST-level navigation**: `analyze_codebase`, `search_symbols`, `find_callers`, and comment-invariant `structural_search` let an agent orient in a codebase without reading every file into context.
- **Pre-validated symbol patching**: `patch_symbol` splices a single function or shape and validates it before writing to disk, preserving unrelated code and comments.
- **Isolated colocated tests**: `M "test"` functions live next to the code they verify and run in sandboxed processes via `llmlang test` or `run_symbol_tests`, returning structured JSON that maps failures back to the target symbol's AST fingerprint.

## 7. Comparison Summary

| Dimension | Mainstream GC / Scripting (Python, Node.js, Go, Java, C#) | Mainstream Systems (C, C++, Rust) | `llmlang` |
| --- | --- | --- | --- |
| Primary author target | Humans | Humans | LLMs and coding agents |
| Syntax token density | Medium to verbose | Verbose | High density (prefix-arity AST) |
| Memory safety model | Garbage collection / runtime checks | Manual (C/C++) or borrow checker (Rust) | Affine ownership (`>` / `$`) + LIFO drops, no GC |
| Concurrency ergonomics | Event loop (`async`/`await`) or goroutines/threads | Threads or colored `async` | Pinned stackful coroutines + explicit `par`/`fan`/`pmap` & `chan:<T>` |
| Default data layout | Object/heap-scattered (AoS) | Manual AoS or SoA | 64-byte-aligned columnar SoA |
| Fixed-point `money` type | External library or `Decimal` boilerplate | External crate/library | Built-in primitive (`money`) |
| Agent-native AST MCP server | External / language-specific LSP wrappers | External / LSP wrappers | Built-in `llm-mcp` with pre-validated `patch_symbol` |
| Ecosystem breadth | Massive | Large | Focused on backend services, data pipelines, and `LlmDriverV1` plugins |

## 8. Honest Trade-Offs: When Not to Use `llmlang`

Every engineering choice carries trade-offs, and `llmlang` is intentionally narrow:
- **Human-first codebases**: If human engineers will hand-edit the source code every day without an agent in the loop, prefix-arity syntax will feel foreign compared to Go, Python, or TypeScript.
- **Browser and GUI applications**: `llmlang` targets 64-bit native server and CLI environments (x86_64, aarch64, riscv64). WebAssembly is not a target because the runtime requires OS threads and sockets.
- **Deep proprietary SDK ecosystems**: If a workload consists mostly of calling a massive Python ML framework or a vendor-specific JVM/.NET SDK that has no HTTP API or C ABI boundary, staying in that host ecosystem avoids unnecessary FFI glue.

Where `llmlang` shines is agent-generated backend services, financial and ledger APIs, data-transformation pipelines, and high-throughput microservices where token efficiency, deterministic safety, small binaries, and native performance directly cut operating costs.

## 9. See the Difference in Practice

Claims about language ergonomics and performance should pass a sniff test on real code. The [Rosetta dataset](../rosetta/README.md) in this repository houses equivalent, runnable service implementations in `llmlang`, Go, Python, Node.js, C#, and Java so you can compare token counts, binary sizes, build workflows, and runtime behavior directly.
