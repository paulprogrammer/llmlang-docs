using System.Globalization;

static string Fmt4(double v) =>
    (Math.Abs(v) < 0.00005 ? 0.0 : v).ToString("F4", CultureInfo.InvariantCulture);

static void PrintCircuit(string title, StateVec sv)
{
    Console.WriteLine(title);
    double total = 0.0;
    for (int i = 0; i < 8; i++)
    {
        double p = sv.Re[i] * sv.Re[i] + sv.Im[i] * sv.Im[i];
        total += p;
        if (p > 0.000001)
        {
            string ket = Convert.ToString(i, 2).PadLeft(3, '0');
            Console.WriteLine($"  |{ket}>: amp=({Fmt4(sv.Re[i])}, {Fmt4(sv.Im[i])}i)  P={Fmt4(p)}");
        }
    }
    Console.WriteLine($"  total_prob={Fmt4(total)}");
}

var ghz = new StateVec();
ghz.H(0);
ghz.Cnot(0, 1);
ghz.Cnot(1, 2);
PrintCircuit("Circuit 1: GHZ State (H q0 -> CNOT q0,q1 -> CNOT q1,q2)", ghz);

var tof = new StateVec();
tof.H(0);
tof.Z(0);
tof.H(0);
tof.X(1);
tof.Toffoli(0, 1, 2);
PrintCircuit("Circuit 2: Interference + Toffoli (H-Z-H q0, X q1, CCNOT q0,q1,q2)", tof);

var ph = new StateVec();
ph.H(0);
ph.S(0);
ph.Cnot(0, 2);
PrintCircuit("Circuit 3: Phase Entanglement (H q0 -> S q0 -> CNOT q0,q2)", ph);

sealed class StateVec
{
    private const double InvSqrt2 = 0.7071067811865476;
    public double[] Re { get; } = new double[8];
    public double[] Im { get; } = new double[8];

    public StateVec() => Re[0] = 1.0;

    private static int Mask(int q) => 1 << (2 - q);

    private void Swap(int i, int j)
    {
        (Re[i], Re[j]) = (Re[j], Re[i]);
        (Im[i], Im[j]) = (Im[j], Im[i]);
    }

    public void X(int q)
    {
        int m = Mask(q);
        for (int i = 0; i < 8; i++) if ((i & m) == 0) Swap(i, i | m);
    }

    public void Z(int q)
    {
        int m = Mask(q);
        for (int i = 0; i < 8; i++) if ((i & m) != 0) { Re[i] = -Re[i]; Im[i] = -Im[i]; }
    }

    public void S(int q)
    {
        int m = Mask(q);
        for (int i = 0; i < 8; i++)
        {
            if ((i & m) != 0)
            {
                double r = Re[i], im = Im[i];
                Re[i] = -im;
                Im[i] = r;
            }
        }
    }

    public void H(int q)
    {
        int m = Mask(q);
        for (int i = 0; i < 8; i++)
        {
            if ((i & m) == 0)
            {
                int j = i | m;
                double r0 = Re[i], m0 = Im[i], r1 = Re[j], m1 = Im[j];
                Re[i] = (r0 + r1) * InvSqrt2;
                Im[i] = (m0 + m1) * InvSqrt2;
                Re[j] = (r0 - r1) * InvSqrt2;
                Im[j] = (m0 - m1) * InvSqrt2;
            }
        }
    }

    public void Cnot(int ctrl, int target)
    {
        int cm = Mask(ctrl), tm = Mask(target);
        for (int i = 0; i < 8; i++) if ((i & cm) != 0 && (i & tm) == 0) Swap(i, i | tm);
    }

    public void Toffoli(int c1, int c2, int target)
    {
        int c1m = Mask(c1), c2m = Mask(c2), tm = Mask(target);
        for (int i = 0; i < 8; i++) if ((i & c1m) != 0 && (i & c2m) != 0 && (i & tm) == 0) Swap(i, i | tm);
    }
}
