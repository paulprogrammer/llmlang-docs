using System.Threading.Channels;

const long total = 5000;
var opts = new BoundedChannelOptions(16) { FullMode = BoundedChannelFullMode.Wait };
var q1 = Channel.CreateBounded<(long Seq, long Amount)>(opts);
var q2 = Channel.CreateBounded<(long Seq, long Net)>(opts);

var producer = Task.Run(async () =>
{
    for (long seq = 1; seq <= total; seq++)
    {
        await q1.Writer.WriteAsync((seq, 100 + ((seq * 37) % 900)));
    }
    q1.Writer.Complete();
});

var transformer = Task.Run(async () =>
{
    await foreach (var (seq, amt) in q1.Reader.ReadAllAsync())
    {
        long net = seq % 2 == 0 ? amt - (amt * 5) / 100 : amt + 10;
        await q2.Writer.WriteAsync((seq, net));
    }
    q2.Writer.Complete();
});

var consumer = Task.Run(async () =>
{
    long count = 0, sumSeq = 0, sumNet = 0;
    await foreach (var (seq, net) in q2.Reader.ReadAllAsync())
    {
        count++;
        sumSeq += seq;
        sumNet += net;
    }
    return (count, sumSeq, sumNet);
});

await Task.WhenAll(producer, transformer, consumer);
var (consumed, sumSeq, sumNet) = await consumer;
Console.WriteLine($"produced={total} consumed={consumed} sum_seq={sumSeq} sum_net={sumNet}");
