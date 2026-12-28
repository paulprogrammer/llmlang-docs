# llmlang Documentation, Examples, and Rosetta Dataset

This repository holds the public documentation, standalone examples, and multi-language Rosetta service dataset for `llmlang`. Everything in this repository is dedicated to the public domain under [CC0 1.0 Universal](./LICENSE).

The `llmlang` compiler and runtime live in the separate [llmlang repository](https://github.com/paulprogrammer/llmlang) under GPLv3 with the `llmlang` Runtime Exception. Publishing the specification, guides, examples, and Rosetta corpus here under CC0 removes licensing friction for readers, downstream adopters, benchmark harnesses, and training or evaluation pipelines.

## Repository Layout

| Path | Contents |
| --- | --- |
| [LLM_SPEC.md](./LLM_SPEC.md) | High-density core language specification (`v2.1`) for LLM and human reference. Optional parts for HTTP, databases, and concurrency live in [docs/spec/](./docs/spec/). |
| [LLM_SPEC.txt](./LLM_SPEC.txt) | Plain-text copy of the core specification with less Markdown markup, for model prompts. |
| [STABILITY.md](./STABILITY.md) | `2.x` SemVer stability contract across grammar, `.llmi`, diagnostics, `LlmDriverV1`, and `llm-mcp`. |
| [CHANGELOG.md](./CHANGELOG.md) | Release history and notable changes. |
| [docs/](./docs/) | User, setup, upgrade, standard module, component, database, Driver SDK, MCP, diagnostics, and design documentation. |
| [examples/](./examples/) | Standalone `.llm` programs covering core language features. |
| [rosetta/](./rosetta/) | Equivalent service implementations in `llmlang`, Go, Python, Node.js, C#, and Java (run all via `rosetta/run_all.sh`). |
| [editors/](./editors/) | Syntax highlighting rulesets for TextMate/VS Code/Shiki, Sublime, Vim/Neovim, Zed/Tree-sitter, Highlight.js, Prism, and Pygments. |
| [CONTRIBUTING.md](./CONTRIBUTING.md) | CC0 contribution waiver and verification guidelines. |
| [llms.txt](./llms.txt) | Concise AI-crawler entry point indexing core docs and Rosetta datasets. |
| [LICENSE](./LICENSE) | CC0 1.0 Universal Public Domain Dedication. |

## File Extensions

| Extension / File | Purpose |
| --- | --- |
| `.llm` | `llmlang` source files (executables, libraries, and colocated `M "test"` unit tests). |
| `.llmi` | `llmlang` interface files holding exported typed shapes, function signatures, and `@ffi` directives for `I mod symbol` imports. Emitted automatically for modules with exports (`X`) or via `--emit-sig`. |
| `.llms` | Pre-1.0 legacy name for structural signature files. The compiler always writes and resolves `.llmi`. |
| `component.toml` | Component manifest paired with `<id>.llmi` for opt-in native components and 3rd-party plugins. |
| `.o` / `.ll` | Compiled native object files (`-c` / `-o`) and textual LLVM IR (`-S` / `--emit-ir`). |

## Documentation Index

### Overview & Core Reference
- [Why llmlang?](./docs/why-llmlang.md): Benefits and trade-offs of `llmlang` versus mainstream languages for LLM and coding-agent workflows.
- [Frequently Asked Questions (Q&A)](./docs/faq.md): Self-contained, answer-first Q&A structured for LLM search, RAG retrieval, and quick reference.
- [LLM Specification](./LLM_SPEC.md): Prefix-arity syntax, affine ownership, static types, everyday module signatures, and common mistakes.
  - [HTTP, Routing, Guards, and Crypto](./docs/spec/http.md)
  - [Databases, Row Helpers, and Joins](./docs/spec/databases.md)
  - [Structured Concurrency and Channels](./docs/spec/concurrency.md)
- [Stability Contract](./STABILITY.md): Frozen `2.x` surfaces and non-contractual internals.
- [Diagnostics Reference](./docs/diagnostics.md): Compiler error codes `E000`-`E033`.
- [Changelog](./CHANGELOG.md): Version history.

### Guides
- [Setup Guide](./docs/setup.md): Installing release tarballs or building from source on Linux, macOS, and Alpine.
- [Upgrading to 2.1](./docs/upgrading.md): Source and runtime changes since 2.0.3, with the fix for each new compile error.
- [User Guide](./docs/user-guide.md): CLI workflow, CPU and sanitizer flags, `money` and `f64` conversions, regex caching, and testing.
- [Standard Modules](./docs/standard-modules.md): `args`, `io`, `dict`, `json`, `str`, and `bytes` usage, failure values, and error codes.
- [Component Libraries](./docs/components.md): Opt-in components (`fetch`, `tls`, `crypto`, `jose`, `multipart`, `spool`, `store`, `store_gcs`) and `-I` discovery.
- [Database Connectors](./docs/databases.md): SQLite, PostgreSQL, DuckDB, named SQL parameters, row helpers (`insert`, `get`, `jn`), and Kubernetes Service Bindings.
- [3P Driver SDK Guide](./docs/driver-sdk.md): Building and loading dynamic `LlmDriverV1` C ABI database plugins.
- [MCP Server Guide](./docs/mcp-guide.md): Using `llm-mcp` for structural codebase traversal and semantic patching.

### Design & Operations
- [Architecture](./docs/design/architecture.md): Compiler pipeline, runtime design, and component linking model.
- [Runtime Internals & Limits](./docs/runtime-internals.md): Memory layout, regex cache, router lowering, SSRF rules, and `LLM_*` environment variables.
- [Guards Specification](./docs/design/SPEC-guards.md): `M "guard"` and `M "deny"` middleware semantics and RFC 9457 denials.
- [Database Helpers Specification](./docs/design/SPEC-db-helpers.md): `db insert`, `db get`, and in-memory `jn` hash joins.
- [Panic Unwinding Specification](./docs/design/SPEC-panic-unwinding.md): Forced-unwind panic recovery and LIFO cleanup guarantees.
- [Release & Soak Qualification](./docs/design/release-and-soak.md): Release process and sustained soak verification.

## Examples & Rosetta Corpus

- **Standalone Examples**: See [examples/README.md](./examples/README.md) for the index of `.llm` example programs and build commands.
- **Rosetta Dataset**: See [rosetta/README.md](./rosetta/README.md) for the multi-language service dataset layout, equivalence contract, and starter template (`rosetta/TEMPLATE/`).

## License

All files in this repository are released under [CC0 1.0 Universal](./LICENSE). To the extent possible under law, all copyright and related or neighboring rights to this work are waived worldwide.
