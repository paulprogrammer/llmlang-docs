import os
import sqlite3

REGIONS = ("us-east", "us-west", "eu-west", "ap-south")
TIERS = ("gold", "silver", "bronze")
SKUS = ("SKU-ALPHA", "SKU-BETA", "SKU-GAMMA", "SKU-DELTA", "SKU-OMEGA")


def status_for(order_id: int) -> str:
    if order_id % 10 == 0:
        return "cancelled"
    if order_id % 3 == 0:
        return "pending"
    return "open"


def main() -> None:
    db_path = os.environ.get("DB_PATH") or "ledger.db"
    conn = sqlite3.connect(db_path, isolation_level=None)
    try:
        conn.execute("PRAGMA journal_mode = WAL")
        conn.execute("PRAGMA synchronous = NORMAL")
        conn.execute("PRAGMA foreign_keys = ON")

        conn.executescript(
            """
            CREATE TABLE accounts (
                id INTEGER PRIMARY KEY,
                region TEXT NOT NULL,
                tier TEXT NOT NULL,
                balance_cents INTEGER NOT NULL
            );
            CREATE TABLE orders (
                id INTEGER PRIMARY KEY,
                account_id INTEGER NOT NULL REFERENCES accounts(id),
                sku TEXT NOT NULL,
                qty INTEGER NOT NULL,
                unit_cents INTEGER NOT NULL,
                status TEXT NOT NULL,
                created_day INTEGER NOT NULL
            );
            CREATE TABLE settlements (
                id INTEGER PRIMARY KEY,
                order_id INTEGER NOT NULL REFERENCES orders(id),
                net_cents INTEGER NOT NULL,
                fee_cents INTEGER NOT NULL,
                settled_day INTEGER NOT NULL
            );
            CREATE INDEX idx_orders_account_status ON orders(account_id, status);
            CREATE INDEX idx_orders_day ON orders(created_day);
            CREATE INDEX idx_settlements_order ON settlements(order_id);
            """
        )

        # Phase 1: Seed 200 accounts
        conn.execute("BEGIN")
        conn.executemany(
            "INSERT INTO accounts (id, region, tier, balance_cents) VALUES (?, ?, ?, ?)",
            [
                (
                    i,
                    REGIONS[i % 4],
                    TIERS[i % 3],
                    100000 + ((i * 137) % 50000),
                )
                for i in range(1, 201)
            ],
        )
        conn.execute("COMMIT")

        # Phase 2: Bulk-insert 10,000 orders in 20 batches of 500
        for batch in range(20):
            base = batch * 500 + 1
            conn.execute("BEGIN")
            conn.executemany(
                "INSERT INTO orders (id, account_id, sku, qty, unit_cents, status, created_day) VALUES (?, ?, ?, ?, ?, ?, ?)",
                [
                    (
                        i,
                        ((i * 73 + 19) % 200) + 1,
                        SKUS[i % 5],
                        (i % 7) + 1,
                        500 + ((i * 31) % 4500),
                        status_for(i),
                        (i % 30) + 1,
                    )
                    for i in range(base, base + 500)
                ],
            )
            conn.execute("COMMIT")

        # Phase 3: Settlement & risk engine
        rows = conn.execute(
            """
            SELECT o.id, o.account_id, o.qty, o.unit_cents, o.status, o.created_day, a.tier
            FROM orders o
            JOIN accounts a ON a.id = o.account_id
            WHERE o.status != 'cancelled'
            ORDER BY o.id
            """
        ).fetchall()

        conn.execute("BEGIN")
        for oid, aid, qty, unit_cents, status, created_day, tier in rows:
            gross = qty * unit_cents
            if tier == "gold":
                disc = (gross * 10) // 100
            elif tier == "silver":
                disc = (gross * 5) // 100
            else:
                disc = 0
            discounted = gross - disc
            if qty < 5:
                fee = (discounted * 3) // 100 + 25
            else:
                fee = (discounted * 2) // 100 + 50
            net = discounted - fee

            if status == "pending" and gross > 20000:
                conn.execute("UPDATE orders SET status = 'flagged' WHERE id = ?", (oid,))
            else:
                conn.execute(
                    "INSERT INTO settlements (id, order_id, net_cents, fee_cents, settled_day) VALUES (?, ?, ?, ?, ?)",
                    (oid, oid, net, fee, created_day + 1),
                )
                conn.execute("UPDATE orders SET status = 'settled' WHERE id = ?", (oid,))
                conn.execute(
                    "UPDATE accounts SET balance_cents = balance_cents + ? WHERE id = ?",
                    (net, aid),
                )
        conn.execute("COMMIT")

        # Phase 4: Prune cancelled orders
        conn.execute("BEGIN")
        conn.execute("DELETE FROM orders WHERE status = 'cancelled'")
        conn.execute("COMMIT")

        # Phase 5: Analytical report
        print("orders_by_status:")
        for status, cnt in conn.execute(
            "SELECT status, COUNT(*) AS cnt FROM orders GROUP BY status ORDER BY status"
        ):
            print(f"  {status}={cnt}")

        print("region_summary:")
        for region, cnt, net, fee in conn.execute(
            """
            SELECT a.region, COUNT(s.id) AS settled_cnt, SUM(s.net_cents) AS total_net, SUM(s.fee_cents) AS total_fee
            FROM settlements s
            JOIN orders o ON o.id = s.order_id
            JOIN accounts a ON a.id = o.account_id
            GROUP BY a.region
            ORDER BY a.region
            """
        ):
            print(f"  {region} count={cnt} net={net} fee={fee}")

        print("top_accounts:")
        for aid, bal in conn.execute(
            "SELECT id, balance_cents FROM accounts ORDER BY balance_cents DESC, id ASC LIMIT 5"
        ):
            print(f"  account={aid} balance={bal}")
    finally:
        conn.close()


if __name__ == "__main__":
    main()
