# 02-sqlite-ledger

A deterministic SQLite stress and order-settlement ledger workload. Every implementation creates a 3-table relational schema with foreign keys and indexes, seeds 200 accounts and 10,000 orders across batched transactions, executes non-trivial pricing/discount/fee/risk application logic against a joined result set, writes settlements and account balance updates transactionally, prunes cancelled orders, and prints an analytical verification summary.

## Contract

- **Interface**: CLI executable configured via the `DB_PATH` environment variable (defaults to `./ledger.db` when unset or empty).
- **SQLite Pragmas**: `PRAGMA journal_mode = WAL; PRAGMA synchronous = NORMAL; PRAGMA foreign_keys = ON;`.
- **Schema**:
  - `accounts (id INTEGER PRIMARY KEY, region TEXT NOT NULL, tier TEXT NOT NULL, balance_cents INTEGER NOT NULL)`
  - `orders (id INTEGER PRIMARY KEY, account_id INTEGER NOT NULL REFERENCES accounts(id), sku TEXT NOT NULL, qty INTEGER NOT NULL, unit_cents INTEGER NOT NULL, status TEXT NOT NULL, created_day INTEGER NOT NULL)`
  - `settlements (id INTEGER PRIMARY KEY, order_id INTEGER NOT NULL REFERENCES orders(id), net_cents INTEGER NOT NULL, fee_cents INTEGER NOT NULL, settled_day INTEGER NOT NULL)`
  - Indexes on `orders(account_id, status)`, `orders(created_day)`, and `settlements(order_id)`.
- **Workload Phases**:
  1. **Seed 200 accounts** (`id = 1..200`) in one transaction:
     - `region`: `id % 4` -> `0: "us-east"`, `1: "us-west"`, `2: "eu-west"`, `3: "ap-south"`
     - `tier`: `id % 3` -> `0: "gold"`, `1: "silver"`, `2: "bronze"`
     - `balance_cents`: `100000 + ((id * 137) % 50000)`
  2. **Insert 10,000 orders** (`id = 1..10000`) in 20 batched transactions of 500 rows:
     - `account_id`: `((id * 73 + 19) % 200) + 1`
     - `sku`: `id % 5` -> `0: "SKU-ALPHA"`, `1: "SKU-BETA"`, `2: "SKU-GAMMA"`, `3: "SKU-DELTA"`, `4: "SKU-OMEGA"`
     - `qty`: `(id % 7) + 1`
     - `unit_cents`: `500 + ((id * 31) % 4500)`
     - `status`: `id % 10 == 0` -> `"cancelled"`, else if `id % 3 == 0` -> `"pending"`, else `"open"`
     - `created_day`: `(id % 30) + 1`
  3. **Settlement & Risk Engine** (single transaction):
     - Query all non-cancelled orders joined with `accounts`, ordered by `o.id`.
     - Compute `gross = qty * unit_cents`.
     - Tier discount (integer division): `gold` -> `gross * 10 / 100`, `silver` -> `gross * 5 / 100`, `bronze` -> `0`.
     - `discounted = gross - discount`.
     - Fee (integer division): if `qty >= 5`, `fee = discounted * 2 / 100 + 50`; else `fee = discounted * 3 / 100 + 25`.
     - `net = discounted - fee`.
     - Risk rule: if `status == "pending"` and `gross > 20000`, update order status to `"flagged"` and skip settlement.
     - Otherwise insert into `settlements` (`id = order_id`, `settled_day = created_day + 1`), update order status to `"settled"`, and increment `accounts.balance_cents` by `net`.
  4. **Prune**: Delete all orders with `status = 'cancelled'` inside a transaction.
  5. **Analytical Report**: Query order counts by status, settlement counts/net/fee by region, and top 5 accounts by `(balance_cents DESC, id ASC)`, printing the exact format in [spec/expected_stdout.txt](./spec/expected_stdout.txt).
- **Stderr**: Empty.
- **Exit Code**: `0`.

## Shared Assets (`./spec/`)

- [spec/expected_stdout.txt](./spec/expected_stdout.txt): Exact deterministic analytical report.
- [spec/test.sh](./spec/test.sh): Builds and runs all six implementations against a fresh temporary SQLite database per language, reporting compile time, run time, total time, and full deployable size.

## Implementations

| Language | Directory | Build / Run Command |
| --- | --- | --- |
| `llmlang` | [llmlang/](./llmlang/) | `llm-clang llmlang/main.llm -o ledger && DB_PATH=/tmp/l.db ./ledger` |
| Go | [go/](./go/) | `cd go && go build -o ledger . && DB_PATH=/tmp/l.db ./ledger` |
| Python | [python/](./python/) | `DB_PATH=/tmp/l.db python3 python/main.py` |
| Node.js | [nodejs/](./nodejs/) | `DB_PATH=/tmp/l.db node nodejs/index.js` |
| C# | [csharp/](./csharp/) | `dotnet build csharp/SqliteLedger.csproj -c Release && DB_PATH=/tmp/l.db dotnet ...` |
| Java | [java/](./java/) | `cd java && mvn -q package && DB_PATH=/tmp/l.db java -jar target/sqlite-ledger.jar` |

## Verification

```bash
./spec/test.sh
```
