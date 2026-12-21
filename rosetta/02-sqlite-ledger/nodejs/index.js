import { DatabaseSync } from "node:sqlite";

const REGIONS = ["us-east", "us-west", "eu-west", "ap-south"];
const TIERS = ["gold", "silver", "bronze"];
const SKUS = ["SKU-ALPHA", "SKU-BETA", "SKU-GAMMA", "SKU-DELTA", "SKU-OMEGA"];

function statusFor(id) {
  if (id % 10 === 0) return "cancelled";
  if (id % 3 === 0) return "pending";
  return "open";
}

const dbPath = process.env.DB_PATH || "ledger.db";
const db = new DatabaseSync(dbPath);

try {
  db.exec(`
    PRAGMA journal_mode = WAL;
    PRAGMA synchronous = NORMAL;
    PRAGMA foreign_keys = ON;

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
  `);

  // Phase 1: Seed 200 accounts
  const insertAcct = db.prepare(
    "INSERT INTO accounts (id, region, tier, balance_cents) VALUES (?, ?, ?, ?)"
  );
  db.exec("BEGIN");
  for (let i = 1; i <= 200; i++) {
    insertAcct.run(i, REGIONS[i % 4], TIERS[i % 3], 100000 + ((i * 137) % 50000));
  }
  db.exec("COMMIT");

  // Phase 2: Bulk-insert 10,000 orders in 20 batches of 500
  const insertOrder = db.prepare(
    "INSERT INTO orders (id, account_id, sku, qty, unit_cents, status, created_day) VALUES (?, ?, ?, ?, ?, ?, ?)"
  );
  for (let batch = 0; batch < 20; batch++) {
    const base = batch * 500 + 1;
    db.exec("BEGIN");
    for (let i = base; i < base + 500; i++) {
      insertOrder.run(
        i,
        ((i * 73 + 19) % 200) + 1,
        SKUS[i % 5],
        (i % 7) + 1,
        500 + ((i * 31) % 4500),
        statusFor(i),
        (i % 30) + 1
      );
    }
    db.exec("COMMIT");
  }

  // Phase 3: Settlement & risk engine
  const rows = db
    .prepare(
      `SELECT o.id, o.account_id, o.qty, o.unit_cents, o.status, o.created_day, a.tier
       FROM orders o
       JOIN accounts a ON a.id = o.account_id
       WHERE o.status != 'cancelled'
       ORDER BY o.id`
    )
    .all();

  const stmtFlag = db.prepare("UPDATE orders SET status = 'flagged' WHERE id = ?");
  const stmtSettle = db.prepare(
    "INSERT INTO settlements (id, order_id, net_cents, fee_cents, settled_day) VALUES (?, ?, ?, ?, ?)"
  );
  const stmtMarkSettled = db.prepare("UPDATE orders SET status = 'settled' WHERE id = ?");
  const stmtBalance = db.prepare(
    "UPDATE accounts SET balance_cents = balance_cents + ? WHERE id = ?"
  );

  db.exec("BEGIN");
  for (const r of rows) {
    const gross = r.qty * r.unit_cents;
    let disc = 0;
    if (r.tier === "gold") {
      disc = Math.trunc((gross * 10) / 100);
    } else if (r.tier === "silver") {
      disc = Math.trunc((gross * 5) / 100);
    }
    const discounted = gross - disc;
    const fee =
      r.qty < 5
        ? Math.trunc((discounted * 3) / 100) + 25
        : Math.trunc((discounted * 2) / 100) + 50;
    const net = discounted - fee;

    if (r.status === "pending" && gross > 20000) {
      stmtFlag.run(r.id);
    } else {
      stmtSettle.run(r.id, r.id, net, fee, r.created_day + 1);
      stmtMarkSettled.run(r.id);
      stmtBalance.run(net, r.account_id);
    }
  }
  db.exec("COMMIT");

  // Phase 4: Prune cancelled orders
  db.exec("BEGIN");
  db.exec("DELETE FROM orders WHERE status = 'cancelled'");
  db.exec("COMMIT");

  // Phase 5: Analytical report
  console.log("orders_by_status:");
  for (const r of db
    .prepare("SELECT status, COUNT(*) AS cnt FROM orders GROUP BY status ORDER BY status")
    .all()) {
    console.log(`  ${r.status}=${r.cnt}`);
  }

  console.log("region_summary:");
  for (const r of db
    .prepare(
      `SELECT a.region, COUNT(s.id) AS settled_cnt, SUM(s.net_cents) AS total_net, SUM(s.fee_cents) AS total_fee
       FROM settlements s
       JOIN orders o ON o.id = s.order_id
       JOIN accounts a ON a.id = o.account_id
       GROUP BY a.region
       ORDER BY a.region`
    )
    .all()) {
    console.log(`  ${r.region} count=${r.settled_cnt} net=${r.total_net} fee=${r.total_fee}`);
  }

  console.log("top_accounts:");
  for (const r of db
    .prepare("SELECT id, balance_cents FROM accounts ORDER BY balance_cents DESC, id ASC LIMIT 5")
    .all()) {
    console.log(`  account=${r.id} balance=${r.balance_cents}`);
  }
} finally {
  db.close();
}
