import java.math.BigDecimal;
import java.math.RoundingMode;

public class Main {
    private static void runNaiveDouble() {
        boolean feeExact = (0.10 + 0.20) == 0.30;
        double bal = 0.0;
        for (int i = 0; i < 10000; i++) {
            double fee = 0.10 + 0.20;
            double item = 19.90;
            double tax = item * 0.085;
            bal += fee + item + tax;
        }
        boolean creditsExact = bal == 218915.0;
        long truncatedCents = (long) (bal * 100);
        for (int i = 0; i < 10000; i++) {
            double fee = 0.10 + 0.20;
            double item = 19.90;
            double tax = item * 0.085;
            bal -= fee + item + tax;
        }
        boolean zeroExact = bal == 0.0;
        System.out.printf("naive:  fee_exact=%b credits_exact=%b truncated_cents=%d zero_exact=%b%n",
                feeExact, creditsExact, truncatedCents, zeroExact);
    }

    private static void runSafeBigDecimal() {
        BigDecimal fee = new BigDecimal("0.10").add(new BigDecimal("0.20"));
        boolean feeExact = fee.compareTo(new BigDecimal("0.30")) == 0;
        BigDecimal item = new BigDecimal("19.90");
        BigDecimal tax = item.multiply(new BigDecimal("0.0850"));
        BigDecimal inv = fee.add(item).add(tax);

        BigDecimal bal = new BigDecimal("0.0000");
        for (int i = 0; i < 10000; i++) {
            bal = bal.add(inv);
        }
        BigDecimal afterCredits = bal;
        boolean creditsExact = afterCredits.compareTo(new BigDecimal("218915.0000")) == 0;
        for (int i = 0; i < 10000; i++) {
            bal = bal.subtract(inv);
        }
        boolean zeroExact = bal.compareTo(BigDecimal.ZERO) == 0;
        System.out.printf("safe:   fee_exact=%b credits=%s credits_exact=%b balance=%s zero_exact=%b%n",
                feeExact,
                afterCredits.setScale(4, RoundingMode.UNNECESSARY).toPlainString(),
                creditsExact,
                bal.setScale(4, RoundingMode.UNNECESSARY).toPlainString(),
                zeroExact);
    }

    public static void main(String[] args) {
        runNaiveDouble();
        runSafeBigDecimal();
    }
}
