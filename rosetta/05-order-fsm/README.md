# 05-order-fsm

A deterministic Order Fulfillment & Payment Finite State Machine (FSM) operating over **10,000** order shapes/structs/objects, each driven through a 12-event sequence (**120,000** total event dispatches) with guard conditions, retry limits, ledger side effects, cancellations, and refund rollbacks.

## State Machine Specification

### Order Record (`10,000` instances, `i = 0..9999`)
- `id = i + 1`
- `state = 0` (`NEW`)
- `amount_cents = 1000 + ((i * 173 + 41) % 14000)`
- `risk_score = (i * 37 + 13) % 100`
- `retries = 0`, `transitions = 0`, `ignored = 0`, `ledger_cents = 0`

### States
`0=NEW`, `1=VALIDATED`, `2=AUTHORIZED`, `3=PACKED`, `4=SHIPPED`, `5=SETTLED`, `6=CANCELLED`, `7=FAILED`, `8=REFUNDED`.

### Events
`0=VALIDATE`, `1=AUTH_OK`, `2=AUTH_DECLINE`, `3=PACK`, `4=SHIP`, `5=SETTLE`, `6=CANCEL`, `7=REFUND`.

### Transition Table & Guards
- `NEW (0)` + `VALIDATE (0)`: if `risk_score >= 85` -> `FAILED (7)`, else -> `VALIDATED (1)`.
- `NEW (0)` + `CANCEL (6)`: -> `CANCELLED (6)`.
- `VALIDATED (1)` + `AUTH_OK (1)`: -> `AUTHORIZED (2)`, `ledger_cents += amount_cents`.
- `VALIDATED (1)` + `AUTH_DECLINE (2)`: `retries += 1`; if `retries >= 3` -> `FAILED (7)`, else stay `VALIDATED (1)`.
- `VALIDATED (1)` + `CANCEL (6)`: -> `CANCELLED (6)`.
- `AUTHORIZED (2)` + `PACK (3)`: if `amount_cents >= 12000` and `risk_score >= 60` -> `CANCELLED (6)` and `ledger_cents -= amount_cents`, else -> `PACKED (3)`.
- `AUTHORIZED (2)` + `CANCEL (6)`: -> `CANCELLED (6)`, `ledger_cents -= amount_cents`.
- `PACKED (3)` + `SHIP (4)`: -> `SHIPPED (4)`.
- `PACKED (3)` + `CANCEL (6)`: -> `CANCELLED (6)`, `ledger_cents -= amount_cents`.
- `SHIPPED (4)` + `SETTLE (5)`: -> `SETTLED (5)`.
- `SHIPPED (4)` + `REFUND (7)`: -> `REFUNDED (8)`, `ledger_cents -= amount_cents`.
- `SETTLED (5)` + `REFUND (7)`: if `amount_cents <= 5000` -> `REFUNDED (8)` and `ledger_cents -= amount_cents`, else ignored.
- All other `(state, event)` pairs increment `ignored` without mutating state. Every matched rule increments `transitions`.

## Verification

```bash
./spec/test.sh
```
