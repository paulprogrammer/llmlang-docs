from decimal import Decimal


def run_naive_float() -> None:
    fee_exact = (0.10 + 0.20) == 0.30
    bal = 0.0
    for _ in range(10000):
        fee = 0.10 + 0.20
        item = 19.90
        tax = item * 0.085
        bal += fee + item + tax
    credits_exact = bal == 218915.0
    truncated_cents = int(bal * 100)
    for _ in range(10000):
        fee = 0.10 + 0.20
        item = 19.90
        tax = item * 0.085
        bal -= fee + item + tax
    zero_exact = bal == 0.0
    print(
        f"naive:  fee_exact={str(fee_exact).lower()} "
        f"credits_exact={str(credits_exact).lower()} "
        f"truncated_cents={truncated_cents} "
        f"zero_exact={str(zero_exact).lower()}"
    )


def run_safe_decimal() -> None:
    fee = Decimal("0.10") + Decimal("0.20")
    fee_exact = fee == Decimal("0.30")
    item = Decimal("19.90")
    tax = item * Decimal("0.0850")
    inv = fee + item + tax

    bal = Decimal("0.0000")
    for _ in range(10000):
        bal += inv
    after_credits = bal
    credits_exact = after_credits == Decimal("218915.0000")
    for _ in range(10000):
        bal -= inv
    zero_exact = bal == Decimal("0.0000")
    print(
        f"safe:   fee_exact={str(fee_exact).lower()} "
        f"credits={after_credits:.4f} "
        f"credits_exact={str(credits_exact).lower()} "
        f"balance={bal:.4f} "
        f"zero_exact={str(zero_exact).lower()}"
    )


if __name__ == "__main__":
    run_naive_float()
    run_safe_decimal()
