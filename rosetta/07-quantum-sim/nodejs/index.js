const INV_SQRT2 = 0.7071067811865476;

class StateVec {
  constructor() {
    this.re = new Float64Array(8);
    this.im = new Float64Array(8);
    this.re[0] = 1.0;
  }

  static mask(q) {
    return 1 << (2 - q);
  }

  swap(i, j) {
    [this.re[i], this.re[j]] = [this.re[j], this.re[i]];
    [this.im[i], this.im[j]] = [this.im[j], this.im[i]];
  }

  x(q) {
    const m = StateVec.mask(q);
    for (let i = 0; i < 8; i++) {
      if ((i & m) === 0) this.swap(i, i | m);
    }
  }

  z(q) {
    const m = StateVec.mask(q);
    for (let i = 0; i < 8; i++) {
      if ((i & m) !== 0) {
        this.re[i] = -this.re[i];
        this.im[i] = -this.im[i];
      }
    }
  }

  s(q) {
    const m = StateVec.mask(q);
    for (let i = 0; i < 8; i++) {
      if ((i & m) !== 0) {
        const r = this.re[i], im = this.im[i];
        this.re[i] = -im;
        this.im[i] = r;
      }
    }
  }

  h(q) {
    const m = StateVec.mask(q);
    for (let i = 0; i < 8; i++) {
      if ((i & m) === 0) {
        const j = i | m;
        const r0 = this.re[i], m0 = this.im[i];
        const r1 = this.re[j], m1 = this.im[j];
        this.re[i] = (r0 + r1) * INV_SQRT2;
        this.im[i] = (m0 + m1) * INV_SQRT2;
        this.re[j] = (r0 - r1) * INV_SQRT2;
        this.im[j] = (m0 - m1) * INV_SQRT2;
      }
    }
  }

  cnot(ctrl, target) {
    const cm = StateVec.mask(ctrl), tm = StateVec.mask(target);
    for (let i = 0; i < 8; i++) {
      if ((i & cm) !== 0 && (i & tm) === 0) this.swap(i, i | tm);
    }
  }

  toffoli(c1, c2, target) {
    const c1m = StateVec.mask(c1), c2m = StateVec.mask(c2), tm = StateVec.mask(target);
    for (let i = 0; i < 8; i++) {
      if ((i & c1m) !== 0 && (i & c2m) !== 0 && (i & tm) === 0) this.swap(i, i | tm);
    }
  }
}

function fmt4(v) {
  return (Math.abs(v) < 0.00005 ? 0.0 : v).toFixed(4);
}

function printCircuit(title, sv) {
  console.log(title);
  let total = 0.0;
  for (let i = 0; i < 8; i++) {
    const p = sv.re[i] * sv.re[i] + sv.im[i] * sv.im[i];
    total += p;
    if (p > 0.000001) {
      const ket = i.toString(2).padStart(3, "0");
      console.log(`  |${ket}>: amp=(${fmt4(sv.re[i])}, ${fmt4(sv.im[i])}i)  P=${fmt4(p)}`);
    }
  }
  console.log(`  total_prob=${fmt4(total)}`);
}

const ghz = new StateVec();
ghz.h(0);
ghz.cnot(0, 1);
ghz.cnot(1, 2);
printCircuit("Circuit 1: GHZ State (H q0 -> CNOT q0,q1 -> CNOT q1,q2)", ghz);

const tof = new StateVec();
tof.h(0);
tof.z(0);
tof.h(0);
tof.x(1);
tof.toffoli(0, 1, 2);
printCircuit("Circuit 2: Interference + Toffoli (H-Z-H q0, X q1, CCNOT q0,q1,q2)", tof);

const ph = new StateVec();
ph.h(0);
ph.s(0);
ph.cnot(0, 2);
printCircuit("Circuit 3: Phase Entanglement (H q0 -> S q0 -> CNOT q0,q2)", ph);
