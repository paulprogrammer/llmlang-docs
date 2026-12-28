# Upgrading to 2.1

`llmlang` 2.1 adds syntax and modules under the `2.x` stability contract, but a program that compiled on 2.0.3 can still fail on 2.1.0. There are two causes: four new reserved words, and stricter checks that reject code earlier compilers accepted silently. Two Rosetta programs in this repository needed the fix described in §2. This guide lists each change with its fix.

## 1. Procedure

1. Install 2.1.0 (see [setup.md](./setup.md)) and confirm with `llmlang --version`.
2. Compile every module and run `llmlang test <dir>`.
3. Fix each diagnostic using the tables below. The compiler reports one error at a time, so repeat until clean.
4. Review the runtime changes in §3. The compiler cannot find those.

## 2. Compile-Time Changes

### New reserved words

`A`, `ge`, `le`, and `ne` are now keywords, and using one as a name fails with `E002`. Rename the function, parameter, field, or binding. Longer names such as `Amount` or `needle` are unaffected.

### Stricter checks

| Code that 2.0.3 accepted | 2.1.0 | Fix |
| :--- | :--- | :--- |
| Extra tokens after a function body | `E001` | Join the steps with `.` or delete the extra tokens |
| `# row id:int` (lowercase shape name) | `E022` | Capitalize the name: `# Row id:int` |
| `: f:int a:int a:int ...` (duplicate parameter) | `E023` | Rename one parameter |
| `? x 1 0` where `x` is `f64` | `E024` | Compare explicitly: `? ne x 0.0 1 0` |
| `&`, `\|`, or `xor` on `f64` | `E024` | Convert to `int` first |
| Two imported shapes with the same name | `E028` | Import only one of them |

The first row is the common one. Before 2.0.6 the compiler dropped trailing tokens, so this `main` compiled even though its final `0` was never part of the function:

```text
: main:int
    rt "8080" 0 h_404
    0
```

An `rt` call is already a complete expression. Sequence the two steps so that `0` becomes the return value:

```text
: main:int
    . rt "8080" 0 h_404
    0
```

This also changes behavior: the old binary returned the result of `rt`, and the new one returns `0`. In longer functions, check whether the dropped tokens were a step you expected to run.

## 3. Runtime Changes

| Area | Change since 2.0.3 |
| :--- | :--- |
| `ju` | Accepts a single object or an array of objects as well as columnar JSON. Empty or unmatched input returns `0` and now sets error `400`. |
| `bytes from_b64`, `from_b64url` | Incorrect `=` padding returns null. Unpadded input is still accepted. |
| `bytes read_file` | Reads `/proc` files that report size zero, and returns null on a read error partway through. |
| `llmlang test` cache | Evicts old entries above 256 MiB or 64 entries. Tune with `LLM_TEST_CACHE_MAX_BYTES` and `LLM_TEST_CACHE_MAX_ENTRIES`. |

## 4. Optional Modernization

Existing `@N` calls, `$` borrows, and `G x f 0` access remain valid, so there is no need to rewrite working code. New code can use the shorter forms:

| Earlier form | 2.1 form |
| :--- | :--- |
| `@2 add $ a $ b` | `add a b` |
| `? cond body 0` | `?! cond body` |
| `? lt $ a $ b 0 1` | `ge a b` |
| `G $ t total 0` and `S $ t total 0 v` | `t.total` and `S t.total v` |
| One `I io ...` line per symbol | `I io stdout stderr exists` |
| Allocating a shape at its maximum size | `N Row 0`, then `A rows` per row |
| `//` above a definition | `///`, which `llmlang docs` can extract |

Explicit `@N` still has a use: the argument count is checked at the call site (`E024`), so a miscounted call is reported where it happens. With bare calls the argument count comes from the callee, and a missing argument consumes the next expression instead. `[ ... ]` around a nested call gives a similar boundary.

A function body still cannot begin with a bare name (`E022`). Start it with `$`, `>`, `@N`, or `[`.

## 5. Tooling

- **Spec for agents:** the specification is split into a core file and three optional parts. Prompts that embed only `LLM_SPEC.md` no longer include HTTP, database, or concurrency rules. Add the parts you need from [docs/spec/](./spec/), or read them from `llm-mcp` (`llm://spec/http`, `llm://spec/databases`, `llm://spec/concurrency`).
- **Interfaces:** regenerate `.llmi` files if you want doc comments in them. The format is otherwise unchanged.
- **CI:** pin the compiler version. A pinned 2.0.3 toolchain will not report any of the errors above.

The full list of changes is in the [changelog](../CHANGELOG.md).
