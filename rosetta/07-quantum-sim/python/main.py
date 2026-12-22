INV_SQRT2 = 0.7071067811865476


class StateVec:
    def __init__(self) -> None:
        self.re = [0.0] * 8
        self.im = [0.0] * 8
        self.re[0] = 1.0

    @staticmethod
    def _mask(q: int) -> int:
        return 1 << (2 - q)

    def _swap(self, i: int, j: int) -> None:
        self.re[i], self.re[j] = self.re[j], self.re[i]
        self.im[i], self.im[j] = self.im[j], self.im[i]

    def x(self, q: int) -> None:
        m = self._mask(q)
        for i in range(8):
            if (i & m) == 0:
                self._swap(i, i | m)

    def z(self, q: int) -> None:
        m = self._mask(q)
        for i in range(8):
            if (i & m) != 0:
                self.re[i] = -self.re[i]
                self.im[i] = -self.im[i]

    def s(self, q: int) -> None:
        m = self._mask(q)
        for i in range(8):
            if (i & m) != 0:
                r, im = self.re[i], self.im[i]
                self.re[i] = -im
                self.im[i] = r

    def h(self, q: int) -> None:
        m = self._mask(q)
        for i in range(8):
            if (i & m) == 0:
                j = i | m
                r0, m0 = self.re[i], self.im[i]
                r1, m1 = self.re[j], self.im[j]
                self.re[i] = (r0 + r1) * INV_SQRT2
                self.im[i] = (m0 + m1) * INV_SQRT2
                self.re[j] = (r0 - r1) * INV_SQRT2
                self.im[j] = (m0 - m1) * INV_SQRT2

    def cnot(self, ctrl: int, target: int) -> None:
        cm, tm = self._mask(ctrl), self._mask(target)
        for i in range(8):
            if (i & cm) != 0 and (i & tm) == 0:
                self._swap(i, i | tm)

    def toffoli(self, c1: int, c2: int, target: int) -> None:
        c1m, c2m, tm = self._mask(c1), self._mask(c2), self._mask(target)
        for i in range(8):
            if (i & c1m) != 0 and (i & c2m) != 0 and (i & tm) == 0:
                self._swap(i, i | tm)


def clean_zero(v: float) -> float:
    return 0.0 if abs(v) < 0.00005 else v


def print_circuit(title: str, sv: StateVec) -> None:
    print(title)
    total = 0.0
    for i in range(8):
        p = sv.re[i] * sv.re[i] + sv.im[i] * sv.im[i]
        total += p
        if p > 0.000001:
            print(f"  |{i:03b}>: amp=({clean_zero(sv.re[i]):.4f}, {clean_zero(sv.im[i]):.4f}i)  P={p:.4f}")
    print(f"  total_prob={total:.4f}")


def main() -> None:
    ghz = StateVec()
    ghz.h(0)
    ghz.cnot(0, 1)
    ghz.cnot(1, 2)
    print_circuit("Circuit 1: GHZ State (H q0 -> CNOT q0,q1 -> CNOT q1,q2)", ghz)

    tof = StateVec()
    tof.h(0)
    tof.z(0)
    tof.h(0)
    tof.x(1)
    tof.toffoli(0, 1, 2)
    print_circuit("Circuit 2: Interference + Toffoli (H-Z-H q0, X q1, CCNOT q0,q1,q2)", tof)

    ph = StateVec()
    ph.h(0)
    ph.s(0)
    ph.cnot(0, 2)
    print_circuit("Circuit 3: Phase Entanglement (H q0 -> S q0 -> CNOT q0,q2)", ph)


if __name__ == "__main__":
    main()
