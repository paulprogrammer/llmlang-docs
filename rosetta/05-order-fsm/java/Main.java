public class Main {
    private static final int NEW = 0, VALIDATED = 1, AUTHORIZED = 2, PACKED = 3, SHIPPED = 4, SETTLED = 5, CANCELLED = 6, FAILED = 7, REFUNDED = 8;
    private static final int VALIDATE = 0, AUTH_OK = 1, AUTH_DECLINE = 2, PACK = 3, SHIP = 4, SETTLE = 5, CANCEL = 6, REFUND = 7;

    static final class OrderFsm {
        final long id;
        int state;
        final long amountCents;
        final long riskScore;
        long retries;
        long transitions;
        long ignored;
        long ledgerCents;

        OrderFsm(long id, long amountCents, long riskScore) {
            this.id = id;
            this.state = NEW;
            this.amountCents = amountCents;
            this.riskScore = riskScore;
        }

        void dispatch(int ev) {
            switch (state) {
                case NEW -> {
                    if (ev == VALIDATE) {
                        state = riskScore < 85 ? VALIDATED : FAILED;
                        transitions++;
                    } else if (ev == CANCEL) {
                        state = CANCELLED;
                        transitions++;
                    } else {
                        ignored++;
                    }
                }
                case VALIDATED -> {
                    if (ev == AUTH_OK) {
                        state = AUTHORIZED;
                        ledgerCents += amountCents;
                        transitions++;
                    } else if (ev == AUTH_DECLINE) {
                        retries++;
                        if (retries >= 3) state = FAILED;
                        transitions++;
                    } else if (ev == CANCEL) {
                        state = CANCELLED;
                        transitions++;
                    } else {
                        ignored++;
                    }
                }
                case AUTHORIZED -> {
                    if (ev == PACK) {
                        if (amountCents >= 12000 && riskScore >= 60) {
                            state = CANCELLED;
                            ledgerCents -= amountCents;
                        } else {
                            state = PACKED;
                        }
                        transitions++;
                    } else if (ev == CANCEL) {
                        state = CANCELLED;
                        ledgerCents -= amountCents;
                        transitions++;
                    } else {
                        ignored++;
                    }
                }
                case PACKED -> {
                    if (ev == SHIP) {
                        state = SHIPPED;
                        transitions++;
                    } else if (ev == CANCEL) {
                        state = CANCELLED;
                        ledgerCents -= amountCents;
                        transitions++;
                    } else {
                        ignored++;
                    }
                }
                case SHIPPED -> {
                    if (ev == SETTLE) {
                        state = SETTLED;
                        transitions++;
                    } else if (ev == REFUND) {
                        state = REFUNDED;
                        ledgerCents -= amountCents;
                        transitions++;
                    } else {
                        ignored++;
                    }
                }
                case SETTLED -> {
                    if (ev == REFUND && amountCents <= 5000) {
                        state = REFUNDED;
                        ledgerCents -= amountCents;
                        transitions++;
                    } else {
                        ignored++;
                    }
                }
                default -> ignored++;
            }
        }
    }

    private static int eventFor(int i, int k) {
        return switch (k) {
            case 0 -> i % 19 == 0 ? CANCEL : VALIDATE;
            case 1 -> i % 5 == 0 ? AUTH_DECLINE : AUTH_OK;
            case 2 -> i % 10 == 0 ? AUTH_DECLINE : AUTH_OK;
            case 3 -> i % 15 == 0 ? AUTH_DECLINE : PACK;
            case 4 -> PACK;
            case 5 -> i % 11 == 0 ? CANCEL : SHIP;
            case 6 -> SHIP;
            case 7 -> i % 7 == 0 ? REFUND : SETTLE;
            case 8 -> SETTLE;
            case 9 -> i % 13 == 0 ? REFUND : VALIDATE;
            case 10 -> AUTH_OK;
            case 11 -> i % 17 == 0 ? CANCEL : SETTLE;
            default -> VALIDATE;
        };
    }

    public static void main(String[] args) {
        final int n = 10000;
        OrderFsm[] orders = new OrderFsm[n];
        for (int i = 0; i < n; i++) {
            orders[i] = new OrderFsm(i + 1, 1000 + ((i * 173L + 41) % 14000), (i * 37L + 13) % 100);
        }

        for (int i = 0; i < n; i++) {
            OrderFsm o = orders[i];
            for (int k = 0; k < 12; k++) {
                o.dispatch(eventFor(i, k));
            }
        }

        long[] counts = new long[9];
        long transitions = 0, ignored = 0, retries = 0, ledgerCents = 0;
        for (int i = 0; i < n; i++) {
            OrderFsm o = orders[i];
            counts[o.state]++;
            transitions += o.transitions;
            ignored += o.ignored;
            retries += o.retries;
            ledgerCents += o.ledgerCents;
        }

        System.out.printf("states: NEW=%d VALIDATED=%d AUTHORIZED=%d PACKED=%d SHIPPED=%d SETTLED=%d CANCELLED=%d FAILED=%d REFUNDED=%d%n",
                counts[0], counts[1], counts[2], counts[3], counts[4], counts[5], counts[6], counts[7], counts[8]);
        System.out.printf("totals: transitions=%d ignored=%d retries=%d ledger_cents=%d%n",
                transitions, ignored, retries, ledgerCents);
    }
}
