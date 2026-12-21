import { Worker, isMainThread, workerData } from "node:worker_threads";

const SHARDS = 8;
const ITEMS_PER_SHARD = 100000;

if (isMainThread) {
  const sab = new SharedArrayBuffer(16);
  const shared = new BigInt64Array(sab);

  const workers = [];
  for (let s = 0; s < SHARDS; s++) {
    workers.push(
      new Promise((resolve, reject) => {
        const w = new Worker(new URL(import.meta.url), {
          workerData: { shardId: s, sab },
        });
        w.on("exit", (code) =>
          code === 0 ? resolve() : reject(new Error(`worker exited ${code}`))
        );
        w.on("error", reject);
      })
    );
  }
  await Promise.all(workers);
  console.log(`shards=${SHARDS} items=${shared[1]} total_net=${shared[0]}`);
} else {
  const { shardId, sab } = workerData;
  const shared = new BigInt64Array(sab);
  const baseTx = shardId * ITEMS_PER_SHARD;
  let localSum = 0;

  for (let i = 0; i < ITEMS_PER_SHARD; i++) {
    const tx = baseTx + i;
    const base = 100 + ((tx * 73 + 19) % 9900);
    const risk = (tx * 31 + 7) % 100;
    const tier = tx % 3;
    const disc =
      tier === 0 ? Math.trunc((base * 10) / 100) : tier === 1 ? Math.trunc((base * 5) / 100) : 0;
    const discounted = base - disc;
    let net;
    if (risk < 50) {
      net = discounted - 2;
    } else if (risk < 80) {
      net = discounted - (Math.trunc((discounted * 2) / 100) + 5);
    } else {
      net = discounted - (Math.trunc((discounted * 4) / 100) + 15);
    }
    localSum += net;
  }

  Atomics.add(shared, 0, BigInt(localSum));
  Atomics.add(shared, 1, BigInt(ITEMS_PER_SHARD));
}
