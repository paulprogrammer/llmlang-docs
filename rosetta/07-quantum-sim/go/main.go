package main

import (
	"fmt"
	"math"
)

const invSqrt2 = 0.7071067811865476

type StateVec struct {
	re [8]float64
	im [8]float64
}

func newZero() *StateVec {
	var sv StateVec
	sv.re[0] = 1.0
	return &sv
}

func qubitMask(q int) int {
	return 1 << (2 - q)
}

func (sv *StateVec) swap(i, j int) {
	sv.re[i], sv.re[j] = sv.re[j], sv.re[i]
	sv.im[i], sv.im[j] = sv.im[j], sv.im[i]
}

func (sv *StateVec) X(q int) {
	m := qubitMask(q)
	for i := 0; i < 8; i++ {
		if i&m == 0 {
			sv.swap(i, i|m)
		}
	}
}

func (sv *StateVec) Z(q int) {
	m := qubitMask(q)
	for i := 0; i < 8; i++ {
		if i&m != 0 {
			sv.re[i] = -sv.re[i]
			sv.im[i] = -sv.im[i]
		}
	}
}

func (sv *StateVec) S(q int) {
	m := qubitMask(q)
	for i := 0; i < 8; i++ {
		if i&m != 0 {
			r, im := sv.re[i], sv.im[i]
			sv.re[i] = -im
			sv.im[i] = r
		}
	}
}

func (sv *StateVec) H(q int) {
	m := qubitMask(q)
	for i := 0; i < 8; i++ {
		if i&m == 0 {
			j := i | m
			r0, m0 := sv.re[i], sv.im[i]
			r1, m1 := sv.re[j], sv.im[j]
			sv.re[i] = (r0 + r1) * invSqrt2
			sv.im[i] = (m0 + m1) * invSqrt2
			sv.re[j] = (r0 - r1) * invSqrt2
			sv.im[j] = (m0 - m1) * invSqrt2
		}
	}
}

func (sv *StateVec) CNOT(ctrl, target int) {
	cm, tm := qubitMask(ctrl), qubitMask(target)
	for i := 0; i < 8; i++ {
		if i&cm != 0 && i&tm == 0 {
			sv.swap(i, i|tm)
		}
	}
}

func (sv *StateVec) Toffoli(c1, c2, target int) {
	c1m, c2m, tm := qubitMask(c1), qubitMask(c2), qubitMask(target)
	for i := 0; i < 8; i++ {
		if i&c1m != 0 && i&c2m != 0 && i&tm == 0 {
			sv.swap(i, i|tm)
		}
	}
}

func cleanZero(v float64) float64 {
	if math.Abs(v) < 0.00005 {
		return 0.0
	}
	return v
}

func printCircuit(title string, sv *StateVec) {
	fmt.Println(title)
	total := 0.0
	for i := 0; i < 8; i++ {
		p := sv.re[i]*sv.re[i] + sv.im[i]*sv.im[i]
		total += p
		if p > 0.000001 {
			fmt.Printf("  |%03b>: amp=(%.4f, %.4fi)  P=%.4f\n", i, cleanZero(sv.re[i]), cleanZero(sv.im[i]), p)
		}
	}
	fmt.Printf("  total_prob=%.4f\n", total)
}

func main() {
	ghz := newZero()
	ghz.H(0)
	ghz.CNOT(0, 1)
	ghz.CNOT(1, 2)
	printCircuit("Circuit 1: GHZ State (H q0 -> CNOT q0,q1 -> CNOT q1,q2)", ghz)

	tof := newZero()
	tof.H(0)
	tof.Z(0)
	tof.H(0)
	tof.X(1)
	tof.Toffoli(0, 1, 2)
	printCircuit("Circuit 2: Interference + Toffoli (H-Z-H q0, X q1, CCNOT q0,q1,q2)", tof)

	ph := newZero()
	ph.H(0)
	ph.S(0)
	ph.CNOT(0, 2)
	printCircuit("Circuit 3: Phase Entanglement (H q0 -> S q0 -> CNOT q0,q2)", ph)
}
