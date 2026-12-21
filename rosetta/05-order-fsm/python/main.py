from dataclasses import dataclass

NEW, VALIDATED, AUTHORIZED, PACKED, SHIPPED, SETTLED, CANCELLED, FAILED, REFUNDED = range(9)
VALIDATE, AUTH_OK, AUTH_DECLINE, PACK, SHIP, SETTLE, CANCEL, REFUND = range(8)


@dataclass(slots=True)
class OrderFsm:
    id: int
    state: int
    amount_cents: int
    risk_score: int
    retries: int = 0
    transitions: int = 0
    ignored: int = 0
    ledger_cents: int = 0

    def dispatch(self, ev: int) -> None:
        st = self.state
        if st == NEW:
            if ev == VALIDATE:
                self.state = VALIDATED if self.risk_score < 85 else FAILED
                self.transitions += 1
            elif ev == CANCEL:
                self.state = CANCELLED
                self.transitions += 1
            else:
                self.ignored += 1
        elif st == VALIDATED:
            if ev == AUTH_OK:
                self.state = AUTHORIZED
                self.ledger_cents += self.amount_cents
                self.transitions += 1
            elif ev == AUTH_DECLINE:
                self.retries += 1
                if self.retries >= 3:
                    self.state = FAILED
                self.transitions += 1
            elif ev == CANCEL:
                self.state = CANCELLED
                self.transitions += 1
            else:
                self.ignored += 1
        elif st == AUTHORIZED:
            if ev == PACK:
                if self.amount_cents >= 12000 and self.risk_score >= 60:
                    self.state = CANCELLED
                    self.ledger_cents -= self.amount_cents
                else:
                    self.state = PACKED
                self.transitions += 1
            elif ev == CANCEL:
                self.state = CANCELLED
                self.ledger_cents -= self.amount_cents
                self.transitions += 1
            else:
                self.ignored += 1
        elif st == PACKED:
            if ev == SHIP:
                self.state = SHIPPED
                self.transitions += 1
            elif ev == CANCEL:
                self.state = CANCELLED
                self.ledger_cents -= self.amount_cents
                self.transitions += 1
            else:
                self.ignored += 1
        elif st == SHIPPED:
            if ev == SETTLE:
                self.state = SETTLED
                self.transitions += 1
            elif ev == REFUND:
                self.state = REFUNDED
                self.ledger_cents -= self.amount_cents
                self.transitions += 1
            else:
                self.ignored += 1
        elif st == SETTLED:
            if ev == REFUND and self.amount_cents <= 5000:
                self.state = REFUNDED
                self.ledger_cents -= self.amount_cents
                self.transitions += 1
            else:
                self.ignored += 1
        else:
            self.ignored += 1


def event_for(i: int, k: int) -> int:
    if k == 0:
        return CANCEL if i % 19 == 0 else VALIDATE
    if k == 1:
        return AUTH_DECLINE if i % 5 == 0 else AUTH_OK
    if k == 2:
        return AUTH_DECLINE if i % 10 == 0 else AUTH_OK
    if k == 3:
        return AUTH_DECLINE if i % 15 == 0 else PACK
    if k == 4:
        return PACK
    if k == 5:
        return CANCEL if i % 11 == 0 else SHIP
    if k == 6:
        return SHIP
    if k == 7:
        return REFUND if i % 7 == 0 else SETTLE
    if k == 8:
        return SETTLE
    if k == 9:
        return REFUND if i % 13 == 0 else VALIDATE
    if k == 10:
        return AUTH_OK
    if k == 11:
        return CANCEL if i % 17 == 0 else SETTLE
    return VALIDATE


def main() -> None:
    n = 10000
    orders = [
        OrderFsm(
            id=i + 1,
            state=NEW,
            amount_cents=1000 + ((i * 173 + 41) % 14000),
            risk_score=(i * 37 + 13) % 100,
        )
        for i in range(n)
    ]

    for i, o in enumerate(orders):
        for k in range(12):
            o.dispatch(event_for(i, k))

    counts = [0] * 9
    transitions = ignored = retries = ledger_cents = 0
    for o in orders:
        counts[o.state] += 1
        transitions += o.transitions
        ignored += o.ignored
        retries += o.retries
        ledger_cents += o.ledger_cents

    print(
        f"states: NEW={counts[0]} VALIDATED={counts[1]} AUTHORIZED={counts[2]} "
        f"PACKED={counts[3]} SHIPPED={counts[4]} SETTLED={counts[5]} "
        f"CANCELLED={counts[6]} FAILED={counts[7]} REFUNDED={counts[8]}"
    )
    print(
        f"totals: transitions={transitions} ignored={ignored} "
        f"retries={retries} ledger_cents={ledger_cents}"
    )


if __name__ == "__main__":
    main()
