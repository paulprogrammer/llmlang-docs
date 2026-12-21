# Service Name

Replace this line with a concise problem statement describing what the service does and why it exists in the Rosetta dataset.

## Contract

- **Interface**: HTTP / CLI / worker (specify transport, port/env vars, and endpoints or subcommands).
- **Data Model**: Reference shared schemas in `./spec/`.
- **Health Endpoints** (for HTTP services): `/livez`, `/readyz`, and `/healthz` (if applicable).
- **Error Handling**: Specify exact HTTP status codes or exit codes and error payload format.

## Shared Assets (`./spec/`)

List the contract files stored in `./spec/`:
- OpenAPI / JSON schemas
- SQL migrations or seed fixtures (if stateful)
- Contract test vectors or verification script

## Implementations

| Language | Directory | Build / Run Command |
| --- | --- | --- |
| `llmlang` | [llmlang/](./llmlang/) | `llm-clang ...` |
| Go | [go/](./go/) | `go run .` |
| Python | [python/](./python/) | `...` |
| Node.js | [nodejs/](./nodejs/) | `...` |
| C# | [csharp/](./csharp/) | `dotnet run` |
| Java | [java/](./java/) | `...` |

## Verification

Document the exact command(s) used to validate any implementation against `./spec/`.
