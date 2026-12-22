from concurrent.futures import ThreadPoolExecutor
import queue

TOTAL = 5000
CAP = 16


def producer(q1: queue.Queue) -> int:
    for seq in range(1, TOTAL + 1):
        q1.put((seq, 100 + ((seq * 37) % 900)))
    q1.put(None)
    return TOTAL


def transformer(q1: queue.Queue, q2: queue.Queue) -> None:
    while True:
        item = q1.get()
        if item is None:
            q2.put(None)
            return
        seq, amt = item
        net = amt - (amt * 5) // 100 if seq % 2 == 0 else amt + 10
        q2.put((seq, net))


def consumer(q2: queue.Queue) -> tuple[int, int, int]:
    count = sum_seq = sum_net = 0
    while True:
        item = q2.get()
        if item is None:
            return count, sum_seq, sum_net
        seq, net = item
        count += 1
        sum_seq += seq
        sum_net += net


def main() -> None:
    q1: queue.Queue = queue.Queue(maxsize=CAP)
    q2: queue.Queue = queue.Queue(maxsize=CAP)
    with ThreadPoolExecutor(max_workers=3) as pool:
        fp = pool.submit(producer, q1)
        ft = pool.submit(transformer, q1, q2)
        fc = pool.submit(consumer, q2)
        produced = fp.result()
        ft.result()
        consumed, sum_seq, sum_net = fc.result()
    print(f"produced={produced} consumed={consumed} sum_seq={sum_seq} sum_net={sum_net}")


if __name__ == "__main__":
    main()
