import java.sql.Connection;
import java.sql.DriverManager;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.Statement;
import java.util.ArrayList;
import java.util.List;

public class Main {
    private static final String[] REGIONS = {"us-east", "us-west", "eu-west", "ap-south"};
    private static final String[] TIERS = {"gold", "silver", "bronze"};
    private static final String[] SKUS = {"SKU-ALPHA", "SKU-BETA", "SKU-GAMMA", "SKU-DELTA", "SKU-OMEGA"};

    private record OpenOrder(long id, long accountId, long qty, long unitCents, String status, long createdDay, String tier) {}

    private static String statusFor(long id) {
        if (id % 10 == 0) return "cancelled";
        if (id % 3 == 0) return "pending";
        return "open";
    }

    public static void main(String[] args) throws Exception {
        String dbPath = System.getenv("DB_PATH");
        if (dbPath == null || dbPath.isEmpty()) {
            dbPath = "ledger.db";
        }

        try (Connection conn = DriverManager.getConnection("jdbc:sqlite:" + dbPath)) {
            try (Statement st = conn.createStatement()) {
                st.execute("PRAGMA journal_mode = WAL");
                st.execute("PRAGMA synchronous = NORMAL");
                st.execute("PRAGMA foreign_keys = ON");
                st.execute("""
                    CREATE TABLE accounts (
                        id INTEGER PRIMARY KEY,
                        region TEXT NOT NULL,
                        tier TEXT NOT NULL,
                        balance_cents INTEGER NOT NULL
                    )""");
                st.execute("""
                    CREATE TABLE orders (
                        id INTEGER PRIMARY KEY,
                        account_id INTEGER NOT NULL REFERENCES accounts(id),
                        sku TEXT NOT NULL,
                        qty INTEGER NOT NULL,
                        unit_cents INTEGER NOT NULL,
                        status TEXT NOT NULL,
                        created_day INTEGER NOT NULL
                    )""");
                st.execute("""
                    CREATE TABLE settlements (
                        id INTEGER PRIMARY KEY,
                        order_id INTEGER NOT NULL REFERENCES orders(id),
                        net_cents INTEGER NOT NULL,
                        fee_cents INTEGER NOT NULL,
                        settled_day INTEGER NOT NULL
                    )""");
                st.execute("CREATE INDEX idx_orders_account_status ON orders(account_id, status)");
                st.execute("CREATE INDEX idx_orders_day ON orders(created_day)");
                st.execute("CREATE INDEX idx_settlements_order ON settlements(order_id)");
            }

            conn.setAutoCommit(false);

            // Phase 1: Seed 200 accounts
            try (PreparedStatement ps = conn.prepareStatement(
                    "INSERT INTO accounts (id, region, tier, balance_cents) VALUES (?, ?, ?, ?)")) {
                for (long i = 1; i <= 200; i++) {
                    ps.setLong(1, i);
                    ps.setString(2, REGIONS[(int) (i % 4)]);
                    ps.setString(3, TIERS[(int) (i % 3)]);
                    ps.setLong(4, 100000 + ((i * 137) % 50000));
                    ps.addBatch();
                }
                ps.executeBatch();
            }
            conn.commit();

            // Phase 2: Bulk-insert 10,000 orders in 20 batches of 500
            try (PreparedStatement ps = conn.prepareStatement(
                    "INSERT INTO orders (id, account_id, sku, qty, unit_cents, status, created_day) VALUES (?, ?, ?, ?, ?, ?, ?)")) {
                for (long batch = 0; batch < 20; batch++) {
                    long base = batch * 500 + 1;
                    for (long i = base; i < base + 500; i++) {
                        ps.setLong(1, i);
                        ps.setLong(2, ((i * 73 + 19) % 200) + 1);
                        ps.setString(3, SKUS[(int) (i % 5)]);
                        ps.setLong(4, (i % 7) + 1);
                        ps.setLong(5, 500 + ((i * 31) % 4500));
                        ps.setString(6, statusFor(i));
                        ps.setLong(7, (i % 30) + 1);
                        ps.addBatch();
                    }
                    ps.executeBatch();
                    conn.commit();
                }
            }

            // Phase 3: Settlement & risk engine
            List<OpenOrder> openOrders = new ArrayList<>(9000);
            try (Statement st = conn.createStatement();
                 ResultSet rs = st.executeQuery("""
                    SELECT o.id, o.account_id, o.qty, o.unit_cents, o.status, o.created_day, a.tier
                    FROM orders o
                    JOIN accounts a ON a.id = o.account_id
                    WHERE o.status != 'cancelled'
                    ORDER BY o.id""")) {
                while (rs.next()) {
                    openOrders.add(new OpenOrder(
                        rs.getLong(1),
                        rs.getLong(2),
                        rs.getLong(3),
                        rs.getLong(4),
                        rs.getString(5),
                        rs.getLong(6),
                        rs.getString(7)
                    ));
                }
            }

            try (PreparedStatement psFlag = conn.prepareStatement("UPDATE orders SET status = 'flagged' WHERE id = ?");
                 PreparedStatement psSettle = conn.prepareStatement("INSERT INTO settlements (id, order_id, net_cents, fee_cents, settled_day) VALUES (?, ?, ?, ?, ?)");
                 PreparedStatement psMark = conn.prepareStatement("UPDATE orders SET status = 'settled' WHERE id = ?");
                 PreparedStatement psBal = conn.prepareStatement("UPDATE accounts SET balance_cents = balance_cents + ? WHERE id = ?")) {
                for (OpenOrder o : openOrders) {
                    long gross = o.qty() * o.unitCents();
                    long disc = switch (o.tier()) {
                        case "gold" -> (gross * 10) / 100;
                        case "silver" -> (gross * 5) / 100;
                        default -> 0;
                    };
                    long discounted = gross - disc;
                    long fee = o.qty() < 5 ? (discounted * 3) / 100 + 25 : (discounted * 2) / 100 + 50;
                    long net = discounted - fee;

                    if (o.status().equals("pending") && gross > 20000) {
                        psFlag.setLong(1, o.id());
                        psFlag.executeUpdate();
                    } else {
                        psSettle.setLong(1, o.id());
                        psSettle.setLong(2, o.id());
                        psSettle.setLong(3, net);
                        psSettle.setLong(4, fee);
                        psSettle.setLong(5, o.createdDay() + 1);
                        psSettle.executeUpdate();

                        psMark.setLong(1, o.id());
                        psMark.executeUpdate();

                        psBal.setLong(1, net);
                        psBal.setLong(2, o.accountId());
                        psBal.executeUpdate();
                    }
                }
            }
            conn.commit();

            // Phase 4: Prune cancelled orders
            try (Statement st = conn.createStatement()) {
                st.executeUpdate("DELETE FROM orders WHERE status = 'cancelled'");
            }
            conn.commit();

            // Phase 5: Analytical report
            System.out.println("orders_by_status:");
            try (Statement st = conn.createStatement();
                 ResultSet rs = st.executeQuery("SELECT status, COUNT(*) AS cnt FROM orders GROUP BY status ORDER BY status")) {
                while (rs.next()) {
                    System.out.printf("  %s=%d%n", rs.getString(1), rs.getLong(2));
                }
            }

            System.out.println("region_summary:");
            try (Statement st = conn.createStatement();
                 ResultSet rs = st.executeQuery("""
                    SELECT a.region, COUNT(s.id) AS settled_cnt, SUM(s.net_cents) AS total_net, SUM(s.fee_cents) AS total_fee
                    FROM settlements s
                    JOIN orders o ON o.id = s.order_id
                    JOIN accounts a ON a.id = o.account_id
                    GROUP BY a.region
                    ORDER BY a.region""")) {
                while (rs.next()) {
                    System.out.printf("  %s count=%d net=%d fee=%d%n",
                        rs.getString(1), rs.getLong(2), rs.getLong(3), rs.getLong(4));
                }
            }

            System.out.println("top_accounts:");
            try (Statement st = conn.createStatement();
                 ResultSet rs = st.executeQuery("SELECT id, balance_cents FROM accounts ORDER BY balance_cents DESC, id ASC LIMIT 5")) {
                while (rs.next()) {
                    System.out.printf("  account=%d balance=%d%n", rs.getLong(1), rs.getLong(2));
                }
            }
        }
    }
}
