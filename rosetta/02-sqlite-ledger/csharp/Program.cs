using Microsoft.Data.Sqlite;

string[] regions = ["us-east", "us-west", "eu-west", "ap-south"];
string[] tiers = ["gold", "silver", "bronze"];
string[] skus = ["SKU-ALPHA", "SKU-BETA", "SKU-GAMMA", "SKU-DELTA", "SKU-OMEGA"];

static string StatusFor(long id) =>
    id % 10 == 0 ? "cancelled" : id % 3 == 0 ? "pending" : "open";

static void Exec(SqliteConnection conn, string sql)
{
    using var cmd = conn.CreateCommand();
    cmd.CommandText = sql;
    cmd.ExecuteNonQuery();
}

var dbPath = Environment.GetEnvironmentVariable("DB_PATH");
if (string.IsNullOrEmpty(dbPath))
{
    dbPath = "ledger.db";
}

using var conn = new SqliteConnection($"Data Source={dbPath};Pooling=False");
conn.Open();

Exec(conn, "PRAGMA journal_mode = WAL");
Exec(conn, "PRAGMA synchronous = NORMAL");
Exec(conn, "PRAGMA foreign_keys = ON");

Exec(conn, """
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
""");

// Phase 1: Seed 200 accounts
using (var tx = conn.BeginTransaction())
using (var cmd = conn.CreateCommand())
{
    cmd.Transaction = tx;
    cmd.CommandText = "INSERT INTO accounts (id, region, tier, balance_cents) VALUES ($id, $region, $tier, $bal)";
    var pId = cmd.Parameters.Add("$id", SqliteType.Integer);
    var pRegion = cmd.Parameters.Add("$region", SqliteType.Text);
    var pTier = cmd.Parameters.Add("$tier", SqliteType.Text);
    var pBal = cmd.Parameters.Add("$bal", SqliteType.Integer);
    cmd.Prepare();

    for (long i = 1; i <= 200; i++)
    {
        pId.Value = i;
        pRegion.Value = regions[i % 4];
        pTier.Value = tiers[i % 3];
        pBal.Value = 100000 + ((i * 137) % 50000);
        cmd.ExecuteNonQuery();
    }
    tx.Commit();
}

// Phase 2: Bulk-insert 10,000 orders in 20 batches of 500
for (long batch = 0; batch < 20; batch++)
{
    long baseId = batch * 500 + 1;
    using var tx = conn.BeginTransaction();
    using var cmd = conn.CreateCommand();
    cmd.Transaction = tx;
    cmd.CommandText = "INSERT INTO orders (id, account_id, sku, qty, unit_cents, status, created_day) VALUES ($id, $aid, $sku, $qty, $unit, $st, $day)";
    var pId = cmd.Parameters.Add("$id", SqliteType.Integer);
    var pAid = cmd.Parameters.Add("$aid", SqliteType.Integer);
    var pSku = cmd.Parameters.Add("$sku", SqliteType.Text);
    var pQty = cmd.Parameters.Add("$qty", SqliteType.Integer);
    var pUnit = cmd.Parameters.Add("$unit", SqliteType.Integer);
    var pSt = cmd.Parameters.Add("$st", SqliteType.Text);
    var pDay = cmd.Parameters.Add("$day", SqliteType.Integer);
    cmd.Prepare();

    for (long i = baseId; i < baseId + 500; i++)
    {
        pId.Value = i;
        pAid.Value = ((i * 73 + 19) % 200) + 1;
        pSku.Value = skus[i % 5];
        pQty.Value = (i % 7) + 1;
        pUnit.Value = 500 + ((i * 31) % 4500);
        pSt.Value = StatusFor(i);
        pDay.Value = (i % 30) + 1;
        cmd.ExecuteNonQuery();
    }
    tx.Commit();
}

// Phase 3: Settlement & risk engine
var openOrders = new List<(long Id, long AccountId, long Qty, long UnitCents, string Status, long CreatedDay, string Tier)>(9000);
using (var cmd = conn.CreateCommand())
{
    cmd.CommandText = """
        SELECT o.id, o.account_id, o.qty, o.unit_cents, o.status, o.created_day, a.tier
        FROM orders o
        JOIN accounts a ON a.id = o.account_id
        WHERE o.status != 'cancelled'
        ORDER BY o.id
    """;
    using var reader = cmd.ExecuteReader();
    while (reader.Read())
    {
        openOrders.Add((
            reader.GetInt64(0),
            reader.GetInt64(1),
            reader.GetInt64(2),
            reader.GetInt64(3),
            reader.GetString(4),
            reader.GetInt64(5),
            reader.GetString(6)
        ));
    }
}

using (var tx = conn.BeginTransaction())
using (var cmdFlag = conn.CreateCommand())
using (var cmdSettle = conn.CreateCommand())
using (var cmdMark = conn.CreateCommand())
using (var cmdBal = conn.CreateCommand())
{
    cmdFlag.Transaction = tx;
    cmdFlag.CommandText = "UPDATE orders SET status = 'flagged' WHERE id = $id";
    var pFlagId = cmdFlag.Parameters.Add("$id", SqliteType.Integer);
    cmdFlag.Prepare();

    cmdSettle.Transaction = tx;
    cmdSettle.CommandText = "INSERT INTO settlements (id, order_id, net_cents, fee_cents, settled_day) VALUES ($id, $oid, $net, $fee, $day)";
    var pSId = cmdSettle.Parameters.Add("$id", SqliteType.Integer);
    var pSOid = cmdSettle.Parameters.Add("$oid", SqliteType.Integer);
    var pSNet = cmdSettle.Parameters.Add("$net", SqliteType.Integer);
    var pSFee = cmdSettle.Parameters.Add("$fee", SqliteType.Integer);
    var pSDay = cmdSettle.Parameters.Add("$day", SqliteType.Integer);
    cmdSettle.Prepare();

    cmdMark.Transaction = tx;
    cmdMark.CommandText = "UPDATE orders SET status = 'settled' WHERE id = $id";
    var pMarkId = cmdMark.Parameters.Add("$id", SqliteType.Integer);
    cmdMark.Prepare();

    cmdBal.Transaction = tx;
    cmdBal.CommandText = "UPDATE accounts SET balance_cents = balance_cents + $delta WHERE id = $id";
    var pBalDelta = cmdBal.Parameters.Add("$delta", SqliteType.Integer);
    var pBalId = cmdBal.Parameters.Add("$id", SqliteType.Integer);
    cmdBal.Prepare();

    foreach (var o in openOrders)
    {
        long gross = o.Qty * o.UnitCents;
        long disc = o.Tier switch
        {
            "gold" => (gross * 10) / 100,
            "silver" => (gross * 5) / 100,
            _ => 0
        };
        long discounted = gross - disc;
        long fee = o.Qty < 5 ? (discounted * 3) / 100 + 25 : (discounted * 2) / 100 + 50;
        long net = discounted - fee;

        if (o.Status == "pending" && gross > 20000)
        {
            pFlagId.Value = o.Id;
            cmdFlag.ExecuteNonQuery();
        }
        else
        {
            pSId.Value = o.Id;
            pSOid.Value = o.Id;
            pSNet.Value = net;
            pSFee.Value = fee;
            pSDay.Value = o.CreatedDay + 1;
            cmdSettle.ExecuteNonQuery();

            pMarkId.Value = o.Id;
            cmdMark.ExecuteNonQuery();

            pBalDelta.Value = net;
            pBalId.Value = o.AccountId;
            cmdBal.ExecuteNonQuery();
        }
    }
    tx.Commit();
}

// Phase 4: Prune cancelled orders
using (var tx = conn.BeginTransaction())
{
    Exec(conn, "DELETE FROM orders WHERE status = 'cancelled'");
    tx.Commit();
}

// Phase 5: Analytical report
Console.WriteLine("orders_by_status:");
using (var cmd = conn.CreateCommand())
{
    cmd.CommandText = "SELECT status, COUNT(*) AS cnt FROM orders GROUP BY status ORDER BY status";
    using var r = cmd.ExecuteReader();
    while (r.Read())
    {
        Console.WriteLine($"  {r.GetString(0)}={r.GetInt64(1)}");
    }
}

Console.WriteLine("region_summary:");
using (var cmd = conn.CreateCommand())
{
    cmd.CommandText = """
        SELECT a.region, COUNT(s.id) AS settled_cnt, SUM(s.net_cents) AS total_net, SUM(s.fee_cents) AS total_fee
        FROM settlements s
        JOIN orders o ON o.id = s.order_id
        JOIN accounts a ON a.id = o.account_id
        GROUP BY a.region
        ORDER BY a.region
    """;
    using var r = cmd.ExecuteReader();
    while (r.Read())
    {
        Console.WriteLine($"  {r.GetString(0)} count={r.GetInt64(1)} net={r.GetInt64(2)} fee={r.GetInt64(3)}");
    }
}

Console.WriteLine("top_accounts:");
using (var cmd = conn.CreateCommand())
{
    cmd.CommandText = "SELECT id, balance_cents FROM accounts ORDER BY balance_cents DESC, id ASC LIMIT 5";
    using var r = cmd.ExecuteReader();
    while (r.Read())
    {
        Console.WriteLine($"  account={r.GetInt64(0)} balance={r.GetInt64(1)}");
    }
}
