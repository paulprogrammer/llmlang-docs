package main

import "fmt"

const (
	StateNew = iota
	StateValidated
	StateAuthorized
	StatePacked
	StateShipped
	StateSettled
	StateCancelled
	StateFailed
	StateRefunded
)

const (
	EvValidate = iota
	EvAuthOk
	EvAuthDecline
	EvPack
	EvShip
	EvSettle
	EvCancel
	EvRefund
)

type OrderFsm struct {
	ID          int64
	State       int
	AmountCents int64
	RiskScore   int64
	Retries     int64
	Transitions int64
	Ignored     int64
	LedgerCents int64
}

func (o *OrderFsm) Dispatch(ev int) {
	switch o.State {
	case StateNew:
		switch ev {
		case EvValidate:
			if o.RiskScore < 85 {
				o.State = StateValidated
			} else {
				o.State = StateFailed
			}
			o.Transitions++
		case EvCancel:
			o.State = StateCancelled
			o.Transitions++
		default:
			o.Ignored++
		}
	case StateValidated:
		switch ev {
		case EvAuthOk:
			o.State = StateAuthorized
			o.LedgerCents += o.AmountCents
			o.Transitions++
		case EvAuthDecline:
			o.Retries++
			if o.Retries >= 3 {
				o.State = StateFailed
			}
			o.Transitions++
		case EvCancel:
			o.State = StateCancelled
			o.Transitions++
		default:
			o.Ignored++
		}
	case StateAuthorized:
		switch ev {
		case EvPack:
			if o.AmountCents >= 12000 && o.RiskScore >= 60 {
				o.State = StateCancelled
				o.LedgerCents -= o.AmountCents
			} else {
				o.State = StatePacked
			}
			o.Transitions++
		case EvCancel:
			o.State = StateCancelled
			o.LedgerCents -= o.AmountCents
			o.Transitions++
		default:
			o.Ignored++
		}
	case StatePacked:
		switch ev {
		case EvShip:
			o.State = StateShipped
			o.Transitions++
		case EvCancel:
			o.State = StateCancelled
			o.LedgerCents -= o.AmountCents
			o.Transitions++
		default:
			o.Ignored++
		}
	case StateShipped:
		switch ev {
		case EvSettle:
			o.State = StateSettled
			o.Transitions++
		case EvRefund:
			o.State = StateRefunded
			o.LedgerCents -= o.AmountCents
			o.Transitions++
		default:
			o.Ignored++
		}
	case StateSettled:
		if ev == EvRefund && o.AmountCents <= 5000 {
			o.State = StateRefunded
			o.LedgerCents -= o.AmountCents
			o.Transitions++
		} else {
			o.Ignored++
		}
	default:
		o.Ignored++
	}
}

func eventFor(i, k int) int {
	switch k {
	case 0:
		if i%19 == 0 {
			return EvCancel
		}
		return EvValidate
	case 1:
		if i%5 == 0 {
			return EvAuthDecline
		}
		return EvAuthOk
	case 2:
		if i%10 == 0 {
			return EvAuthDecline
		}
		return EvAuthOk
	case 3:
		if i%15 == 0 {
			return EvAuthDecline
		}
		return EvPack
	case 4:
		return EvPack
	case 5:
		if i%11 == 0 {
			return EvCancel
		}
		return EvShip
	case 6:
		return EvShip
	case 7:
		if i%7 == 0 {
			return EvRefund
		}
		return EvSettle
	case 8:
		return EvSettle
	case 9:
		if i%13 == 0 {
			return EvRefund
		}
		return EvValidate
	case 10:
		return EvAuthOk
	case 11:
		if i%17 == 0 {
			return EvCancel
		}
		return EvSettle
	default:
		return EvValidate
	}
}

func main() {
	const n = 10000
	orders := make([]OrderFsm, n)
	for i := 0; i < n; i++ {
		orders[i] = OrderFsm{
			ID:          int64(i + 1),
			State:       StateNew,
			AmountCents: 1000 + int64((i*173+41)%14000),
			RiskScore:   int64((i*37 + 13) % 100),
		}
	}

	for i := 0; i < n; i++ {
		for k := 0; k < 12; k++ {
			orders[i].Dispatch(eventFor(i, k))
		}
	}

	var counts [9]int64
	var transitions, ignored, retries, ledgerCents int64
	for i := 0; i < n; i++ {
		o := &orders[i]
		counts[o.State]++
		transitions += o.Transitions
		ignored += o.Ignored
		retries += o.Retries
		ledgerCents += o.LedgerCents
	}

	fmt.Printf("states: NEW=%d VALIDATED=%d AUTHORIZED=%d PACKED=%d SHIPPED=%d SETTLED=%d CANCELLED=%d FAILED=%d REFUNDED=%d\n",
		counts[0], counts[1], counts[2], counts[3], counts[4], counts[5], counts[6], counts[7], counts[8])
	fmt.Printf("totals: transitions=%d ignored=%d retries=%d ledger_cents=%d\n",
		transitions, ignored, retries, ledgerCents)
}
