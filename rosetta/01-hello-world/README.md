# 01-hello-world

Minimal CLI baseline verifying toolchain setup, build commands, stdout handling, and exit code behavior across all six Rosetta target languages.

## Contract

- **Interface**: CLI executable (no arguments, no stdin).
- **Stdout**: Exact UTF-8 line `Hello, world!\n` (matching [spec/expected_stdout.txt](./spec/expected_stdout.txt)).
- **Stderr**: Empty.
- **Exit Code**: `0`.

## Shared Assets (`./spec/`)

- [spec/expected_stdout.txt](./spec/expected_stdout.txt): Exact expected standard output.
- [spec/test.sh](./spec/test.sh): Verification script that builds and runs every language implementation in an isolated temporary directory and asserts stdout, stderr, and exit code.

## Implementations

| Language | Directory | Build / Run Command |
| --- | --- | --- |
| `llmlang` | [llmlang/](./llmlang/) | `llm-clang llmlang/main.llm -o hello && ./hello` |
| Go | [go/](./go/) | `cd go && go run .` |
| Python | [python/](./python/) | `python3 python/main.py` |
| Node.js | [nodejs/](./nodejs/) | `node nodejs/index.js` |
| C# | [csharp/](./csharp/) | `dotnet run --project csharp/HelloWorld.csproj` |
| Java | [java/](./java/) | `javac -d /tmp/hw java/Main.java && java -cp /tmp/hw Main` |

## Verification

Run all six implementations:

```bash
./spec/test.sh
```

Run a subset by language name:

```bash
./spec/test.sh llmlang go python
```
