import java.util.Locale;

public class Main {
    private static final double INV_SQRT2 = 0.7071067811865476;

    static final class StateVec {
        final double[] re = new double[8];
        final double[] im = new double[8];

        StateVec() {
            re[0] = 1.0;
        }

        private static int mask(int q) {
            return 1 << (2 - q);
        }

        private void swap(int i, int j) {
            double tr = re[i]; re[i] = re[j]; re[j] = tr;
            double ti = im[i]; im[i] = im[j]; im[j] = ti;
        }

        void x(int q) {
            int m = mask(q);
            for (int i = 0; i < 8; i++) if ((i & m) == 0) swap(i, i | m);
        }

        void z(int q) {
            int m = mask(q);
            for (int i = 0; i < 8; i++) if ((i & m) != 0) { re[i] = -re[i]; im[i] = -im[i]; }
        }

        void s(int q) {
            int m = mask(q);
            for (int i = 0; i < 8; i++) {
                if ((i & m) != 0) {
                    double r = re[i], m0 = im[i];
                    re[i] = -m0;
                    im[i] = r;
                }
            }
        }

        void h(int q) {
            int m = mask(q);
            for (int i = 0; i < 8; i++) {
                if ((i & m) == 0) {
                    int j = i | m;
                    double r0 = re[i], m0 = im[i], r1 = re[j], m1 = im[j];
                    re[i] = (r0 + r1) * INV_SQRT2;
                    im[i] = (m0 + m1) * INV_SQRT2;
                    re[j] = (r0 - r1) * INV_SQRT2;
                    im[j] = (m0 - m1) * INV_SQRT2;
                }
            }
        }

        void cnot(int ctrl, int target) {
            int cm = mask(ctrl), tm = mask(target);
            for (int i = 0; i < 8; i++) if ((i & cm) != 0 && (i & tm) == 0) swap(i, i | tm);
        }

        void toffoli(int c1, int c2, int target) {
            int c1m = mask(c1), c2m = mask(c2), tm = mask(target);
            for (int i = 0; i < 8; i++) if ((i & c1m) != 0 && (i & c2m) != 0 && (i & tm) == 0) swap(i, i | tm);
        }
    }

    private static double cleanZero(double v) {
        return Math.abs(v) < 0.00005 ? 0.0 : v;
    }

    private static void printCircuit(String title, StateVec sv) {
        System.out.println(title);
        double total = 0.0;
        for (int i = 0; i < 8; i++) {
            double p = sv.re[i] * sv.re[i] + sv.im[i] * sv.im[i];
            total += p;
            if (p > 0.000001) {
                String ket = String.format("%3s", Integer.toBinaryString(i)).replace(' ', '0');
                System.out.printf(Locale.ROOT, "  |%s>: amp=(%.4f, %.4fi)  P=%.4f%n",
                        ket, cleanZero(sv.re[i]), cleanZero(sv.im[i]), p);
            }
        }
        System.out.printf(Locale.ROOT, "  total_prob=%.4f%n", total);
    }

    public static void main(String[] args) {
        StateVec ghz = new StateVec();
        ghz.h(0);
        ghz.cnot(0, 1);
        ghz.cnot(1, 2);
        printCircuit("Circuit 1: GHZ State (H q0 -> CNOT q0,q1 -> CNOT q1,q2)", ghz);

        StateVec tof = new StateVec();
        tof.h(0);
        tof.z(0);
        tof.h(0);
        tof.x(1);
        tof.toffoli(0, 1, 2);
        printCircuit("Circuit 2: Interference + Toffoli (H-Z-H q0, X q1, CCNOT q0,q1,q2)", tof);

        StateVec ph = new StateVec();
        ph.h(0);
        ph.s(0);
        ph.cnot(0, 2);
        printCircuit("Circuit 3: Phase Entanglement (H q0 -> S q0 -> CNOT q0,q2)", ph);
    }
}
