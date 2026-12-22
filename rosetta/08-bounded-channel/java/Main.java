import java.util.concurrent.ArrayBlockingQueue;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;

public class Main {
    private static final long TOTAL = 5000;
    private static final int CAP = 16;

    record Job(long seq, long amount) {}
    record Result(long seq, long net) {}
    record Summary(long count, long sumSeq, long sumNet) {}

    private static final Job JOB_END = new Job(-1, 0);
    private static final Result RES_END = new Result(-1, 0);

    public static void main(String[] args) throws Exception {
        ArrayBlockingQueue<Job> q1 = new ArrayBlockingQueue<>(CAP);
        ArrayBlockingQueue<Result> q2 = new ArrayBlockingQueue<>(CAP);

        try (ExecutorService pool = Executors.newFixedThreadPool(3)) {
            Future<?> prod = pool.submit(() -> {
                try {
                    for (long seq = 1; seq <= TOTAL; seq++) {
                        q1.put(new Job(seq, 100 + ((seq * 37) % 900)));
                    }
                    q1.put(JOB_END);
                } catch (InterruptedException e) {
                    Thread.currentThread().interrupt();
                }
            });

            Future<?> xform = pool.submit(() -> {
                try {
                    while (true) {
                        Job j = q1.take();
                        if (j == JOB_END) {
                            q2.put(RES_END);
                            return;
                        }
                        long net = j.seq() % 2 == 0
                                ? j.amount() - (j.amount() * 5) / 100
                                : j.amount() + 10;
                        q2.put(new Result(j.seq(), net));
                    }
                } catch (InterruptedException e) {
                    Thread.currentThread().interrupt();
                }
            });

            Future<Summary> cons = pool.submit(() -> {
                long count = 0, sumSeq = 0, sumNet = 0;
                try {
                    while (true) {
                        Result r = q2.take();
                        if (r == RES_END) return new Summary(count, sumSeq, sumNet);
                        count++;
                        sumSeq += r.seq();
                        sumNet += r.net();
                    }
                } catch (InterruptedException e) {
                    Thread.currentThread().interrupt();
                    return new Summary(count, sumSeq, sumNet);
                }
            });

            prod.get();
            xform.get();
            Summary s = cons.get();
            System.out.printf("produced=%d consumed=%d sum_seq=%d sum_net=%d%n",
                    TOTAL, s.count(), s.sumSeq(), s.sumNet());
        }
    }
}
