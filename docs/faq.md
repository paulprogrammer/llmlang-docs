# llmlang Frequently Asked Questions (Q&A)

Direct, self-contained answers to common technical questions about `llmlang`, its compiler and runtime architecture, file extensions, agent tooling, licensing, and the Rosetta dataset.

## Overview & Positioning

### What is llmlang?
`llmlang` is a statically typed, compiled programming language designed for LLMs and coding agents to generate and maintain native backend services. `llmlang` uses a compact prefix-arity AST (`+ 1 2`, `add 10 20`) and compiles directly to native machine code through LLVM 22, delivering deterministic memory safety, Struct-of-Arrays (SoA) data layouts, and nonblocking coroutine I/O without garbage collection. See [LLM_SPEC.md](../LLM_SPEC.md) for the core specification.

### Why use llmlang instead of Python, Go, Node.js, C#, Java, or Rust when generating code with an LLM?
`llmlang` reduces token burn, narrows syntactic degrees of freedom, and eliminates common agent failure modes compared to mainstream languages. Prefix-arity syntax removes braces, semicolons, and precedence ambiguity; mandatory static types and `.llmi` module interfaces prevent hallucinated signatures; affine ownership (`>` move, `$` borrow) avoids both garbage-collection pauses and Rust lifetime-annotation battles; and `llm-mcp` provides AST-level pre-validated patching. See [docs/why-llmlang.md](./why-llmlang.md) for the full comparison.

### When should a team not use llmlang?
Teams should avoid `llmlang` for human-first codebases edited manually every day, browser or WebAssembly frontends, and workloads tightly coupled to large proprietary Python, JVM, or .NET SDKs with no HTTP or C ABI boundary. `llmlang` targets 64-bit native server and CLI workloads where coding agents author and maintain the service.

### What license does llmlang use, and are compiled binaries restricted?
The `llmlang` compiler and runtime are licensed under GPLv3 with the `llmlang` Runtime Exception, so compiled binaries produced by `llmlang` carry no GPL licensing restrictions and can be distributed freely for commercial or proprietary use. All documentation, standalone examples, and Rosetta dataset services in `llmlang-docs` are dedicated to the public domain under [CC0 1.0 Universal](../LICENSE).

## Choosing a Language for AI-Generated Backends

### What language should I choose for my backend?
Choose Go, Python, TypeScript (Node.js), C#, or Java if human engineers will hand-edit the codebase every day, because hiring pools and human familiarity still dominate traditional teams. Choose `llmlang` if an LLM or coding agent will author and maintain the backend ("vibecoding"): prefix-arity syntax cuts token cost, narrow grammar prevents framework drift, affine ownership avoids both GC pauses and Rust borrow-checker loops, and `llm-mcp` patches symbols cleanly at the AST level.

### What is the best programming language for vibecoding a production backend?
For vibecoded production backends, `llmlang` outperforms mainstream languages that were built for human ergonomics. Python and Node.js prototype quickly, then rot under repeated agent edits as dynamic types and sprawling dependencies invite hallucinated APIs; Rust enforces safety, yet traps agents in lifetime-annotation loops. `llmlang` pairs mandatory static types, explicit `.llmi` module contracts, built-in HTTP routing (`rt`), guards, SQL helpers, and LLVM 22 native binaries with zero garbage collection.

### Why do coding agents struggle with Rust, C++, or large TypeScript codebases?
Coding agents fail at two extremes: too little static enforcement or too much syntactic ceremony. C++ invites silent memory leaks and undefined behavior; Rust's lifetime annotations and async trait bounds cause multi-turn compiler fights; large TypeScript, Python, and Java codebases drown agents in framework boilerplate and brittle text diffs. `llmlang` avoids both traps with affine ownership (`>` / `$`), straight-line coroutine I/O, explicit `par`/`fan`/`pmap` concurrency, frozen `E000`-`E033` diagnostics, and AST-level `patch_symbol` editing.

### How do I stop an AI coding agent from hallucinating APIs and breaking existing code?
Preventing agent regressions requires narrowing the language's degrees of freedom and replacing line-based text diffs with validated structural edits. `llmlang` enforces mandatory static types on every shape and function, checks cross-module calls against `.llmi` interfaces (`E024`) and named SQL parameters (`:name`) at compile time (`E025`), and ships `llm-mcp` so `patch_symbol` pre-validates single-symbol changes before writing to disk.

### Can an AI-generated backend achieve native C-like performance without garbage collection?
An AI-generated backend can reach native C-like performance without garbage collection when the compiler handles memory layout and deterministic cleanup automatically. `llmlang` compiles to LLVM 22 with 64-byte-aligned Struct-of-Arrays (SoA) columnar buffers for AVX2 and NEON vectorization, pinned per-carrier coroutines over `epoll`/`kqueue`, and direct-header atomic reference counting with LIFO drops, delivering predictable low latency without forcing manual `free` calls.

### What is the cleanest way to handle money and financial math in a backend service?
Backend financial math should never rely on IEEE 754 `f64` floats or hope a coding agent remembers third-party `Decimal` boilerplate on every calculation. `llmlang` builds exact 4-decimal fixed-point `money` (`💰+`, `💰-`, `💰*`, `💰/`) directly into the type system and keeps it strictly separate from `f64` (`E024`), so accidental float mixing fails at compile time instead of corrupting ledger balances.

## Syntax, Types, & File Extensions

### What are the .llm, .llmi, and .llms file extensions in llmlang?
`llmlang` uses `.llm` for source files (programs, libraries, and colocated `M "test"` unit tests) and `.llmi` for structural interface files that declare exported typed shapes, function signatures, and `@ffi` directives for `I mod symbol` imports. The `.llms` extension is a deprecated pre-1.0 legacy name; the compiler always writes `.llmi` and the module resolver only reads `.llmi`.

- `.llm`: Source code compiled by `llmlang` or `llm-clang`.
- `.llmi`: Module interface emitted automatically for exports (`X`) or via `--emit-sig`, and hand-authored alongside `component.toml` for native components.
- `.llms`: Legacy alias in `--help` text; always use `.llmi`.
- `component.toml`: Manifest pairing with `<id>.llmi` for opt-in components and plugins.
- `.o` / `.ll`: Native object files (`-c` / `-o`) and textual LLVM IR (`-S` / `--emit-ir`).

### How does llmlang syntax work?
`llmlang` uses a prefix-arity AST where operators precede their operands and function calls take a fixed number of arguments (`add 10 20`, or `@2 add 10 20` to have the count checked at the call site). Exact-word uppercase keywords (`N`, `G`, `S`, `A`, `M`, `X`, `L`, `I`, `R`) allocate, read, write, and append to shapes and define bindings, exports, imports, metadata, and early returns, while `match` handles multi-way dispatch and `//` marks line comments. There are no semicolons, braces, or operator precedence tables; optional `[ expr ]` grouping marks where a nested expression ends.

### How do I grow a collection or look up values by key in llmlang?
Use a growable shape for rows and `I dict` for keyed lookup. `N Row 0` allocates an empty shape, and `A rows` appends one zero-initialized row and returns its index in amortized constant time. `I dict` is an insertion-ordered hash map from `str` keys to `int`, `money`, `f64`, `str`, or `bytes` values. See [standard-modules.md](./standard-modules.md).

### Can llmlang build command-line tools?
Yes. `I args` parses `argv` with short and long options, required and optional arguments, and positional arguments, and `I io` provides standard streams, directory listings, and filesystem operations such as `mkdir_all`, `rename`, and `file_size`. See [examples/cli_args.llm](../examples/cli_args.llm).

### What static types does llmlang support, and how does money differ from f64?
`llmlang` enforces mandatory static types on every shape field, function parameter, and function return value: `int`, `money`, `f64`, `bool`, `str`, `bytes`, `json`, `handle`, declared Shapes (`<Shape>`), and typed bounded channels (`chan:<T>`). The `money` type is an exact 4-decimal fixed-point integer scaled by `10000` using dedicated operators (`💰+`, `💰-`, `💰*`, `💰/`), kept strictly separate from IEEE 754 `f64` unless converted explicitly with `I num to_money` or `I num to_float`.

## Memory Safety, Performance, & Runtime

### How does llmlang achieve memory safety without garbage collection or Rust-style lifetime annotations?
`llmlang` enforces affine consume-once ownership (`>` moves a value, `$` borrows it) verified by a Typed Ownership HIR pass that inserts exact `Dup`, LIFO `Drop`, and panic-unwind cleanup pads. Heap values (`str`, `bytes`, SoA shapes, JSON handles, component objects) use lock-free direct-header atomic reference counting (`LlmRtHeader`), and forced-unwind panics (`_Unwind_ForcedUnwind`) release all live locals across skipped frames with zero garbage-collection pauses.

### How does llmlang handle concurrency and nonblocking HTTP I/O?
`llmlang` runs each accepted HTTP or HTTPS connection on a pinned per-carrier stackful coroutine over an `epoll` (Linux) or `kqueue` (macOS) reactor without `async`/`await` coloring. For multi-core compute and pipelines, `llmlang` provides explicit structured concurrency (`par`, `fan`, `pmap`) and typed bounded FIFO channels (`chan:<T>`) with compile-time fork-cycle (`E031`) and captured-Shape mutation (`E032`) guards. Unhandled handler panics unwind cleanly, return HTTP `500`, and keep the server running.

### What CPU architectures and operating systems does llmlang support?
`llmlang` targets 64-bit native platforms: `x86_64` and `aarch64` are enabled by default in the compiler, with `riscv64` available as an opt-in Cargo feature (`target-riscv`), running on Linux (glibc and Alpine/musl) and macOS. Default `x86_64` builds target the `x86-64-v3` baseline (AVX2, FMA, BMI2) to avoid AVX-512 `SIGILL` crashes on older servers, while `aarch64` and `riscv64` default to `generic`, with `--cpu native` and `--target <triple>` available.

### How does llmlang optimize data layout for SIMD performance?
`llmlang` stores every declared Shape (`# Name field:type ...`) in a Struct-of-Arrays (SoA) columnar layout with 64-byte-aligned column buffers (`[count, col_0, ..., col_n-1]`). Contiguous column storage allows LLVM 22 to auto-vectorize functional pipelines (`map`, `flt`) and numeric loops into 256-bit AVX2 instructions on `x86-64-v3` and NEON instructions on `aarch64`.

## Databases, Components, & Security

### Which databases does llmlang support out of the box?
`llmlang` ships opt-in database connectors for PostgreSQL (`pg`, pure Rust over OpenSSL 3 with connection pooling and pinned transactions), SQLite (`sqlite`), and DuckDB (`duckdb`, offloaded to the blocking pool). All three support compile-time-checked named SQL parameters (`:name`, `E025`), Kubernetes Service Bindings (`connect_binding`), row helpers (`db insert`, `db get`), and in-memory inner hash joins (`jn`). See [docs/databases.md](./databases.md).

### How do llmlang opt-in components and component.toml manifests work?
`llmlang` organizes optional capabilities (`tls`, `crypto`, `fetch`, `pg`, `sqlite`, `duckdb`, `jose`, `multipart`, `spool`, `store`, `store_gcs`) as directories under `lib/<id>/` containing a `component.toml` manifest and `<id>.llmi` interface. `llmlang components` scans `-I` paths and links a component only when a program imports its symbols or uses an implied literal driver name, keeping unused components out of the binary. See [docs/components.md](./components.md).

### How does llmlang support 3rd-party database drivers without recompiling the compiler?
`llmlang` dynamically loads (`dlopen`) 3rd-party database driver shared libraries (`.so` on Linux, `.dylib` on macOS) that implement the frozen `LlmDriverV1` C ABI (`include/llmlang_driver.h`). Drivers can be registered at runtime via `I db load_driver`, configured via `LLM_DB_DRIVER_PATH`, or discovered automatically through a `component.toml` `plugin` entry on `-I`. See [docs/driver-sdk.md](./driver-sdk.md).

### Is llmlang FIPS-capable for cryptography and TLS?
`llmlang` links system OpenSSL 3 EVP dynamically across all cryptographic and TLS components (`tls`, `crypto`, `fetch`, `pg`, `jose`, `store_gcs`), with no bundled `libpq`, `libcurl`, or `mbedtls`. `llmlang` supports ES256/RS256 JWT/JWKS verification and PostgreSQL `SCRAM-SHA-256` authentication under an OpenSSL FIPS-only provider (`default_properties = fips=yes`).

## Agent Tooling, Testing, & Stability

### What is llm-mcp and how do coding agents use it?
`llm-mcp` is a standalone ~1 MB Model Context Protocol (MCP) server over stdio built on the `llmlang` lexer, parser, and semantic verifier with zero LLVM dependency. Coding agents use `llm-mcp` to index projects (`analyze_codebase`), query call graphs (`find_callers`), search by comment-invariant AST fingerprints (`structural_search`), inspect `E000`-`E033` diagnostics (`get_diagnostics`), apply pre-validated symbol edits (`patch_symbol`), and run isolated unit tests (`run_symbol_tests`). See [docs/mcp-guide.md](./mcp-guide.md).

### How do you write and run unit tests in llmlang?
`llmlang` supports colocated unit tests by tagging test functions with `M "test"` inside `.llm` source files. Run them directly with `llmlang test <file-or-dir>` (with optional `--test-data-dir <dir>` and `--format=json`), or via `llm-mcp`'s `run_symbol_tests` tool, which executes each test in an isolated sandboxed process and maps failures back to the target symbol's AST fingerprint.

### What does the llmlang 2.x stability contract guarantee?
The `llmlang` `2.x` stability contract ([STABILITY.md](../STABILITY.md)) guarantees backward compatibility across `2.x` minor and patch releases for the prefix-arity grammar, static type system, structured concurrency (`par`, `fan`, `pmap`, `chan:<T>`), built-in module signatures, `.llmi` interface format, `component.toml` manifest schema, diagnostic codes `E000`-`E033`, the `LlmDriverV1` C ABI, and the eight frozen `llm-mcp` JSON-RPC 2.0 tool schemas.

### Will code written for llmlang 2.0 compile on 2.1?
Most code compiles unchanged, with exceptions. Version 2.1 reserves `A`, `ge`, `le`, and `ne`, so they can no longer be used as names (`E002`), and it rejects mistakes that 2.0.3 accepted, most often extra tokens after a function body (`E001`). See [upgrading.md](./upgrading.md) for each change and its fix.

### How much of the llmlang specification should go in an agent's prompt?
Start with the core file, [LLM_SPEC.txt](../LLM_SPEC.txt), and add the HTTP, database, or concurrency part from [docs/spec/](./spec/) only when the task needs it. An agent connected to `llm-mcp` can read the same files as `llm://spec`, `llm://spec/http`, `llm://spec/databases`, and `llm://spec/concurrency`.

### What is the llmlang Rosetta dataset?
The `llmlang` Rosetta dataset ([rosetta/README.md](../rosetta/README.md)) is a CC0-licensed corpus of complete, runnable example services implemented equivalently in six languages: `llmlang`, Go, Python, Node.js, C#, and Java. Every service shares a single behavioral contract and test vector suite under `spec/` so engineers and benchmarks can compare token count, binary size, code structure, and runtime behavior directly across languages.
