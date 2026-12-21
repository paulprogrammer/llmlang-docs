package main

import (
	"fmt"
	"sync"
)

const (
	shards        = 8
	itemsPerShard = 100000
)

func runShard(shardID int64, mu *sync.Mutex, totalNet, totalItems *int64, wg *sync.WaitGroup) {
	defer wg.Done()
	baseTx := shardID * itemsPerShard
	var localSum int64
	for i := int64(0); i < itemsPerShard; i++ {
		tx := baseTx + i
		base := 100 + ((tx*73 + 19) % 9900)
		risk := (tx*31 + 7) % 100
		var disc int64
		switch tx % 3 {
		case 0:
			disc = (base * 10) / 100
		case 1:
			disc = (base * 5) / 100
		}
		discounted := base - disc
		var net int64
		if risk < 50 {
			net = discounted - 2
		} else if risk < 80 {
			net = discounted - ((discounted*2)/100 + 5)
		} else {
			net = discounted - ((discounted*4)/100 + 15)
		}
		localSum += net
	}

	mu.Lock()
	*totalNet += localSum
	*totalItems += itemsPerShard
	mu.Unlock()
}

func main() {
	var mu sync.Mutex
	var wg sync.WaitGroup
	var totalNet, totalItems int64

	wg.Add(shards)
	for s := int64(0); s < shards; s++ {
		go runShard(s, &mu, &totalNet, &totalItems, &wg)
	}
	wg.Wait()

	fmt.Printf("shards=%d items=%d total_net=%d\n", shards, totalItems, totalNet)
}
