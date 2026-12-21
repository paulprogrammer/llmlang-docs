# 04-money-precision

Demonstrates how naive IEEE 754 floating-point arithmetic (`float64` / `double` / JS `number`) silently corrupts financial reconciliation, and how `llmlang`'s built-in 4-decimal fixed-point `money` type (`%+`, `%-`, `%*`, `%/`) prevents the failure without external libraries or decimal boilerplate.

## Financial Scenario

1. **Line-item check**: Compute `fee = $0.10 + $0.20` and check `fee == $0.30`.
2. **10,000 invoice credits**: For each invoice, compute `item = $19.90`, `tax = item * 8.5%` (`$1.6915`), and `invoice = fee + item + tax` (`$21.8915`), accumulating into `balance`. Exact expected total: `$218,915.0000` (`21891500` cents).
3. **10,000 settlement debits**: Subtract the same `10,000` invoices back out of `balance`. Exact expected closing balance: `$0.0000`.

### Why Naive IEEE 754 Floats Fail
- `0.10 + 0.20` evaluates to `0.30000000000000004` (`!= 0.30`).
- After `10,000` credits, `balance` drifts to `218914.9999999832` (`!= 218915.0`). Truncating to cents loses a penny (`21891499` instead of `21891500`).
- After `10,000` debits, `balance` is `1.2754242106893798e-11` (`!= 0.0`), failing end-of-day zero-balance reconciliation.

### How Each Language Handles It
- **`llmlang`**: Uses built-in `money` literals (`%0.10`, `%19.90`, `%0.0850`) and fixed-point operators (`%+`, `%-`, `%*`). The compiler also blocks accidental mixing of `f64` and `money` with `E024`.
- **Go, Python, Node.js, C#, Java**: Each implementation runs both the naive `float64`/`double`/`number` path (demonstrating the exact reconciliation failure) and a safe fixed-point/decimal path (`int64` scaled by `10000` in Go/Node.js, `decimal.Decimal` in Python, `decimal` in C#, `BigDecimal` in Java).

## Verification

```bash
./spec/test.sh
```
