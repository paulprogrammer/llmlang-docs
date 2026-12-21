package main

import (
	"database/sql"
	"fmt"
	"log"
	"os"

	_ "modernc.org/sqlite"
)

var (
	regions = [4]string{"us-east", "us-west", "eu-west", "ap-south"}
	tiers   = [3]string{"gold", "silver", "bronze"}
	skus    = [5]string{"SKU-ALPHA", "SKU-BETA", "SKU-GAMMA", "SKU-DELTA", "SKU-OMEGA"}
)

type openOrder struct {
	id         int64
	accountID  int64
	qty        int64
	unitCents  int64
	status     string
	createdDay int64
	tier       string
}

func statusFor(id int64) string {
	if id%10 == 0 {
		return "cancelled"
	}
	if id%3 == 0 {
		return "pending"
	}
	return "open"
}

func mustExec(db *sql.DB, q string, args ...any) {
	if _, err := db.Exec(q, args...); err != nil {
		log.Fatalf("exec failed (%s): %v", q, err)
	}
}

func main() {
	dbPath := os.Getenv("DB_PATH")
	if dbPath == "" {
		dbPath = "ledger.db"
	}

	db, err := sql.Open("sqlite", dbPath)
	if err != nil {
		log.Fatalf("open sqlite: %v", err)
	}
	defer db.Close()

	mustExec(db, "PRAGMA journal_mode = WAL")
	mustExec(db, "PRAGMA synchronous = NORMAL")
	mustExec(db, "PRAGMA foreign_keys = ON")

	mustExec(db, `CREATE TABLE accounts (
		id INTEGER PRIMARY KEY,
		region TEXT NOT NULL,
		tier TEXT NOT NULL,
		balance_cents INTEGER NOT NULL
	)`)
	mustExec(db, `CREATE TABLE orders (
		id INTEGER PRIMARY KEY,
		account_id INTEGER NOT NULL REFERENCES accounts(id),
		sku TEXT NOT NULL,
		qty INTEGER NOT NULL,
		unit_cents INTEGER NOT NULL,
		status TEXT NOT NULL,
		created_day INTEGER NOT NULL
	)`)
	mustExec(db, `CREATE TABLE settlements (
		id INTEGER PRIMARY KEY,
		order_id INTEGER NOT NULL REFERENCES orders(id),
		net_cents INTEGER NOT NULL,
		fee_cents INTEGER NOT NULL,
		settled_day INTEGER NOT NULL
	)`)
	mustExec(db, "CREATE INDEX idx_orders_account_status ON orders(account_id, status)")
	mustExec(db, "CREATE INDEX idx_orders_day ON orders(created_day)")
	mustExec(db, "CREATE INDEX idx_settlements_order ON settlements(order_id)")

	// Phase 1: Seed 200 accounts
	tx, err := db.Begin()
	if err != nil {
		log.Fatal(err)
	}
	stmtAcct, err := tx.Prepare("INSERT INTO accounts (id, region, tier, balance_cents) VALUES (?, ?, ?, ?)")
	if err != nil {
		log.Fatal(err)
	}
	for i := int64(1); i <= 200; i++ {
		if _, err := stmtAcct.Exec(i, regions[i%4], tiers[i%3], 100000+((i*137)%50000)); err != nil {
			log.Fatal(err)
		}
	}
	stmtAcct.Close()
	if err := tx.Commit(); err != nil {
		log.Fatal(err)
	}

	// Phase 2: Bulk-insert 10,000 orders in 20 batches of 500
	for batch := int64(0); batch < 20; batch++ {
		base := batch*500 + 1
		tx, err := db.Begin()
		if err != nil {
			log.Fatal(err)
		}
		stmtOrd, err := tx.Prepare("INSERT INTO orders (id, account_id, sku, qty, unit_cents, status, created_day) VALUES (?, ?, ?, ?, ?, ?, ?)")
		if err != nil {
			log.Fatal(err)
		}
		for i := base; i < base+500; i++ {
			if _, err := stmtOrd.Exec(
				i,
				((i*73+19)%200)+1,
				skus[i%5],
				(i%7)+1,
				500+((i*31)%4500),
				statusFor(i),
				(i%30)+1,
			); err != nil {
				log.Fatal(err)
			}
		}
		stmtOrd.Close()
		if err := tx.Commit(); err != nil {
			log.Fatal(err)
		}
	}

	// Phase 3: Settlement & risk engine
	rows, err := db.Query(`
		SELECT o.id, o.account_id, o.qty, o.unit_cents, o.status, o.created_day, a.tier
		FROM orders o
		JOIN accounts a ON a.id = o.account_id
		WHERE o.status != 'cancelled'
		ORDER BY o.id`)
	if err != nil {
		log.Fatal(err)
	}
	var orders []openOrder
	for rows.Next() {
		var o openOrder
		if err := rows.Scan(&o.id, &o.accountID, &o.qty, &o.unitCents, &o.status, &o.createdDay, &o.tier); err != nil {
			log.Fatal(err)
		}
		orders = append(orders, o)
	}
	if err := rows.Err(); err != nil {
		log.Fatal(err)
	}
	rows.Close()

	tx, err = db.Begin()
	if err != nil {
		log.Fatal(err)
	}
	stmtFlag, err := tx.Prepare("UPDATE orders SET status = 'flagged' WHERE id = ?")
	if err != nil {
		log.Fatal(err)
	}
	stmtSettle, err := tx.Prepare("INSERT INTO settlements (id, order_id, net_cents, fee_cents, settled_day) VALUES (?, ?, ?, ?, ?)")
	if err != nil {
		log.Fatal(err)
	}
	stmtMarkSettled, err := tx.Prepare("UPDATE orders SET status = 'settled' WHERE id = ?")
	if err != nil {
		log.Fatal(err)
	}
	stmtBalance, err := tx.Prepare("UPDATE accounts SET balance_cents = balance_cents + ? WHERE id = ?")
	if err != nil {
		log.Fatal(err)
	}

	for _, o := range orders {
		gross := o.qty * o.unitCents
		var disc int64
		switch o.tier {
		case "gold":
			disc = (gross * 10) / 100
		case "silver":
			disc = (gross * 5) / 100
		}
		discounted := gross - disc
		var fee int64
		if o.qty < 5 {
			fee = (discounted*3)/100 + 25
		} else {
			fee = (discounted*2)/100 + 50
		}
		net := discounted - fee

		if o.status == "pending" && gross > 20000 {
			if _, err := stmtFlag.Exec(o.id); err != nil {
				log.Fatal(err)
			}
		} else {
			if _, err := stmtSettle.Exec(o.id, o.id, net, fee, o.createdDay+1); err != nil {
				log.Fatal(err)
			}
			if _, err := stmtMarkSettled.Exec(o.id); err != nil {
				log.Fatal(err)
			}
			if _, err := stmtBalance.Exec(net, o.accountID); err != nil {
				log.Fatal(err)
			}
		}
	}
	stmtFlag.Close()
	stmtSettle.Close()
	stmtMarkSettled.Close()
	stmtBalance.Close()
	if err := tx.Commit(); err != nil {
		log.Fatal(err)
	}

	// Phase 4: Prune cancelled orders
	tx, err = db.Begin()
	if err != nil {
		log.Fatal(err)
	}
	if _, err := tx.Exec("DELETE FROM orders WHERE status = 'cancelled'"); err != nil {
		log.Fatal(err)
	}
	if err := tx.Commit(); err != nil {
		log.Fatal(err)
	}

	// Phase 5: Analytical report
	fmt.Println("orders_by_status:")
	r1, err := db.Query("SELECT status, COUNT(*) AS cnt FROM orders GROUP BY status ORDER BY status")
	if err != nil {
		log.Fatal(err)
	}
	for r1.Next() {
		var status string
		var cnt int64
		if err := r1.Scan(&status, &cnt); err != nil {
			log.Fatal(err)
		}
		fmt.Printf("  %s=%d\n", status, cnt)
	}
	r1.Close()

	fmt.Println("region_summary:")
	r2, err := db.Query(`
		SELECT a.region, COUNT(s.id) AS settled_cnt, SUM(s.net_cents) AS total_net, SUM(s.fee_cents) AS total_fee
		FROM settlements s
		JOIN orders o ON o.id = s.order_id
		JOIN accounts a ON a.id = o.account_id
		GROUP BY a.region
		ORDER BY a.region`)
	if err != nil {
		log.Fatal(err)
	}
	for r2.Next() {
		var region string
		var cnt, net, fee int64
		if err := r2.Scan(&region, &cnt, &net, &fee); err != nil {
			log.Fatal(err)
		}
		fmt.Printf("  %s count=%d net=%d fee=%d\n", region, cnt, net, fee)
	}
	r2.Close()

	fmt.Println("top_accounts:")
	r3, err := db.Query("SELECT id, balance_cents FROM accounts ORDER BY balance_cents DESC, id ASC LIMIT 5")
	if err != nil {
		log.Fatal(err)
	}
	for r3.Next() {
		var id, bal int64
		if err := r3.Scan(&id, &bal); err != nil {
			log.Fatal(err)
		}
		fmt.Printf("  account=%d balance=%d\n", id, bal)
	}
	r3.Close()
}
