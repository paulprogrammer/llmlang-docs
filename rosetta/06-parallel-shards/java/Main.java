import java.util.ArrayList;
import java.util.List;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;
import java.util.concurrent.locks.ReentrantLock;

public class Main {
    private static final int SHARDS = 8;
    private static final long ITEMS_PER_SHARD = 100_000;

    private static final ReentrantLock LOCK = new ReentrantLock();
    private static long totalNet = 0;
    private static long totalItems = 0;

    private static void runShard(long shardId) {
        long baseTx = shardId * ITEMS_PER_SHARD;
        long localSum = 0;
        for (long i = 0; i < ITEMS_PER_SHARD; i++) {
            long tx = baseTx + i;
            long base = 100 + ((tx * 73 + 19) % 9900);
            long risk = (tx * 31 + 7) % 100;
            long disc = switch ((int) (tx % 3)) {
                case 0 -> (base * 10) / 100;
                case 1 -> (base * 5) / 100;
                default -> 0;
            };
            long discounted = base - disc;
            long net;
            if (risk < 50) {
                net = discounted - 2;
            } else if (risk < 80) {
                net = discounted - ((discounted * 2) / 100 + 5);
            } else {
                net = discounted - ((discounted * 4) / 100 + 15);
            }
            localSum += net;
        }

        LOCK.lock();
        try {
            totalNet += localSum;
            totalItems += ITEMS_PER_SHARD;
        } finally {
            LOCK.unlock();
        }
    }

    public static void main(String[] args) throws Exception {
        try (ExecutorService pool = Executors.newFixedThreadPool(SHARDS)) {
            List<Future<?>> futures = new ArrayList<>(SHARDS);
            for (int s = 0; s < SHARDS; s++) {
                final long shardId = s;
                futures.add(pool.submit(() -> runShard(shardId)));
            }
            for (Future<?> f : futures) {
                f.get();
            }
        }
        System.out.printf("shards=%d items=%d total_net=%d%n", SHARDS, totalItems, totalNet);
    }
}
