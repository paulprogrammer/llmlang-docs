package main

import "fmt"

func runNaiveFloat() {
	a, b := 0.10, 0.20
	feeCheck := (a + b) == 0.30
	bal := 0.0
	for i := 0; i < 10000; i++ {
		fee := 0.10 + 0.20
		item := 19.90
		tax := item * 0.085
		bal += fee + item + tax
	}
	creditsExact := bal == 218915.0
	truncatedCents := int64(bal * 100)

	for i := 0; i < 10000; i++ {
		fee := 0.10 + 0.20
		item := 19.90
		tax := item * 0.085
		bal -= fee + item + tax
	}
	zeroExact := bal == 0.0
	fmt.Printf("naive:  fee_exact=%t credits_exact=%t truncated_cents=%d zero_exact=%t\n",
		feeCheck, creditsExact, truncatedCents, zeroExact)
}

func runSafeFixed() {
	// Manual 4-decimal fixed-point (scaled by 10000) because Go has no built-in decimal/money type.
	const scale = 10000
	fee := int64(1000 + 2000)
	feeExact := fee == 3000
	item := int64(199000)
	tax := (item * 850) / scale
	inv := fee + item + tax

	var bal int64
	for i := 0; i < 10000; i++ {
		bal += inv
	}
	afterCredits := bal
	creditsExact := afterCredits == 218915*scale
	for i := 0; i < 10000; i++ {
		bal -= inv
	}
	zeroExact := bal == 0
	fmt.Printf("safe:   fee_exact=%t credits=%d.%04d credits_exact=%t balance=%d.%04d zero_exact=%t\n",
		feeExact, afterCredits/scale, afterCredits%scale, creditsExact, bal/scale, bal%scale, zeroExact)
}

func main() {
	runNaiveFloat()
	runSafeFixed()
}
