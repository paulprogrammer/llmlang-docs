package main

import (
	"fmt"
	"sync"
)

type Job struct {
	Seq    int64
	Amount int64
}

type Result struct {
	Seq int64
	Net int64
}

func main() {
	const total = int64(5000)
	q1 := make(chan Job, 16)
	q2 := make(chan Result, 16)

	var wg sync.WaitGroup
	var count, sumSeq, sumNet int64

	wg.Add(3)
	go func() {
		defer wg.Done()
		for seq := int64(1); seq <= total; seq++ {
			q1 <- Job{Seq: seq, Amount: 100 + ((seq * 37) % 900)}
		}
		close(q1)
	}()

	go func() {
		defer wg.Done()
		for j := range q1 {
			var net int64
			if j.Seq%2 == 0 {
				net = j.Amount - (j.Amount*5)/100
			} else {
				net = j.Amount + 10
			}
			q2 <- Result{Seq: j.Seq, Net: net}
		}
		close(q2)
	}()

	go func() {
		defer wg.Done()
		for r := range q2 {
			count++
			sumSeq += r.Seq
			sumNet += r.Net
		}
	}()

	wg.Wait()
	fmt.Printf("produced=%d consumed=%d sum_seq=%d sum_net=%d\n", total, count, sumSeq, sumNet)
}
