class BoundedChannel {
  constructor(cap) {
    this.cap = cap;
    this.buf = [];
    this.closed = false;
    this.sendWaiters = [];
    this.recvWaiters = [];
  }

  async send(val) {
    if (this.recvWaiters.length > 0) {
      const resolve = this.recvWaiters.shift();
      resolve({ done: false, value: val });
      return;
    }
    if (this.buf.length >= this.cap) {
      await new Promise((resolve) => this.sendWaiters.push(resolve));
    }
    this.buf.push(val);
  }

  async recv() {
    if (this.buf.length > 0) {
      const value = this.buf.shift();
      if (this.sendWaiters.length > 0) this.sendWaiters.shift()();
      return { done: false, value };
    }
    if (this.closed) return { done: true };
    return new Promise((resolve) => this.recvWaiters.push(resolve));
  }

  close() {
    this.closed = true;
    while (this.recvWaiters.length > 0) {
      this.recvWaiters.shift()({ done: true });
    }
  }
}

const TOTAL = 5000;
const q1 = new BoundedChannel(16);
const q2 = new BoundedChannel(16);

async function producer() {
  for (let seq = 1; seq <= TOTAL; seq++) {
    await q1.send({ seq, amount: 100 + ((seq * 37) % 900) });
  }
  q1.close();
  return TOTAL;
}

async function transformer() {
  while (true) {
    const r = await q1.recv();
    if (r.done) {
      q2.close();
      return;
    }
    const { seq, amount } = r.value;
    const net = seq % 2 === 0 ? amount - Math.trunc((amount * 5) / 100) : amount + 10;
    await q2.send({ seq, net });
  }
}

async function consumer() {
  let count = 0, sumSeq = 0, sumNet = 0;
  while (true) {
    const r = await q2.recv();
    if (r.done) return { count, sumSeq, sumNet };
    count++;
    sumSeq += r.value.seq;
    sumNet += r.value.net;
  }
}

const [produced, , summary] = await Promise.all([producer(), transformer(), consumer()]);
console.log(
  `produced=${produced} consumed=${summary.count} sum_seq=${summary.sumSeq} sum_net=${summary.sumNet}`
);
