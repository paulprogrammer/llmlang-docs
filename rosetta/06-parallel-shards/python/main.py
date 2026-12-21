from concurrent.futures import ThreadPoolExecutor
import threading

SHARDS = 8
ITEMS_PER_SHARD = 100_000


def run_shard(shard_id: int, lock: threading.Lock, shared: list[int]) -> None:
    base_tx = shard_id * ITEMS_PER_SHARD
    local_sum = 0
    for i in range(ITEMS_PER_SHARD):
        tx = base_tx + i
        base = 100 + ((tx * 73 + 19) % 9900)
        risk = (tx * 31 + 7) % 100
        tier = tx % 3
        if tier == 0:
            disc = (base * 10) // 100
        elif tier == 1:
            disc = (base * 5) // 100
        else:
            disc = 0
        discounted = base - disc
        if risk < 50:
            net = discounted - 2
        elif risk < 80:
            net = discounted - ((discounted * 2) // 100 + 5)
        else:
            net = discounted - ((discounted * 4) // 100 + 15)
        local_sum += net

    with lock:
        shared[0] += local_sum
        shared[1] += ITEMS_PER_SHARD


def main() -> None:
    lock = threading.Lock()
    shared = [0, 0]
    with ThreadPoolExecutor(max_workers=SHARDS) as pool:
        futures = [pool.submit(run_shard, s, lock, shared) for s in range(SHARDS)]
        for f in futures:
            f.result()
    print(f"shards={SHARDS} items={shared[1]} total_net={shared[0]}")


if __name__ == "__main__":
    main()
