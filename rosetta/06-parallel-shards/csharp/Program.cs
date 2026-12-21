const int shards = 8;
const long itemsPerShard = 100_000;

object gate = new();
long totalNet = 0;
long totalItems = 0;

var tasks = new Task[shards];
for (int s = 0; s < shards; s++)
{
    long shardId = s;
    tasks[s] = Task.Run(() =>
    {
        long baseTx = shardId * itemsPerShard;
        long localSum = 0;
        for (long i = 0; i < itemsPerShard; i++)
        {
            long tx = baseTx + i;
            long baseVal = 100 + ((tx * 73 + 19) % 9900);
            long risk = (tx * 31 + 7) % 100;
            long disc = (tx % 3) switch
            {
                0 => (baseVal * 10) / 100,
                1 => (baseVal * 5) / 100,
                _ => 0
            };
            long discounted = baseVal - disc;
            long net = risk < 50
                ? discounted - 2
                : risk < 80
                    ? discounted - ((discounted * 2) / 100 + 5)
                    : discounted - ((discounted * 4) / 100 + 15);
            localSum += net;
        }

        lock (gate)
        {
            totalNet += localSum;
            totalItems += itemsPerShard;
        }
    });
}

await Task.WhenAll(tasks);
Console.WriteLine($"shards={shards} items={totalItems} total_net={totalNet}");
