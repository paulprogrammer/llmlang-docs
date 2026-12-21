const NEW = 0, VALIDATED = 1, AUTHORIZED = 2, PACKED = 3, SHIPPED = 4, SETTLED = 5, CANCELLED = 6, FAILED = 7, REFUNDED = 8;
const VALIDATE = 0, AUTH_OK = 1, AUTH_DECLINE = 2, PACK = 3, SHIP = 4, SETTLE = 5, CANCEL = 6, REFUND = 7;

class OrderFsm {
  constructor(id, amountCents, riskScore) {
    this.id = id;
    this.state = NEW;
    this.amountCents = amountCents;
    this.riskScore = riskScore;
    this.retries = 0;
    this.transitions = 0;
    this.ignored = 0;
    this.ledgerCents = 0;
  }

  dispatch(ev) {
    switch (this.state) {
      case NEW:
        if (ev === VALIDATE) {
          this.state = this.riskScore < 85 ? VALIDATED : FAILED;
          this.transitions++;
        } else if (ev === CANCEL) {
          this.state = CANCELLED;
          this.transitions++;
        } else {
          this.ignored++;
        }
        break;
      case VALIDATED:
        if (ev === AUTH_OK) {
          this.state = AUTHORIZED;
          this.ledgerCents += this.amountCents;
          this.transitions++;
        } else if (ev === AUTH_DECLINE) {
          this.retries++;
          if (this.retries >= 3) this.state = FAILED;
          this.transitions++;
        } else if (ev === CANCEL) {
          this.state = CANCELLED;
          this.transitions++;
        } else {
          this.ignored++;
        }
        break;
      case AUTHORIZED:
        if (ev === PACK) {
          if (this.amountCents >= 12000 && this.riskScore >= 60) {
            this.state = CANCELLED;
            this.ledgerCents -= this.amountCents;
          } else {
            this.state = PACKED;
          }
          this.transitions++;
        } else if (ev === CANCEL) {
          this.state = CANCELLED;
          this.ledgerCents -= this.amountCents;
          this.transitions++;
        } else {
          this.ignored++;
        }
        break;
      case PACKED:
        if (ev === SHIP) {
          this.state = SHIPPED;
          this.transitions++;
        } else if (ev === CANCEL) {
          this.state = CANCELLED;
          this.ledgerCents -= this.amountCents;
          this.transitions++;
        } else {
          this.ignored++;
        }
        break;
      case SHIPPED:
        if (ev === SETTLE) {
          this.state = SETTLED;
          this.transitions++;
        } else if (ev === REFUND) {
          this.state = REFUNDED;
          this.ledgerCents -= this.amountCents;
          this.transitions++;
        } else {
          this.ignored++;
        }
        break;
      case SETTLED:
        if (ev === REFUND && this.amountCents <= 5000) {
          this.state = REFUNDED;
          this.ledgerCents -= this.amountCents;
          this.transitions++;
        } else {
          this.ignored++;
        }
        break;
      default:
        this.ignored++;
    }
  }
}

function eventFor(i, k) {
  switch (k) {
    case 0: return i % 19 === 0 ? CANCEL : VALIDATE;
    case 1: return i % 5 === 0 ? AUTH_DECLINE : AUTH_OK;
    case 2: return i % 10 === 0 ? AUTH_DECLINE : AUTH_OK;
    case 3: return i % 15 === 0 ? AUTH_DECLINE : PACK;
    case 4: return PACK;
    case 5: return i % 11 === 0 ? CANCEL : SHIP;
    case 6: return SHIP;
    case 7: return i % 7 === 0 ? REFUND : SETTLE;
    case 8: return SETTLE;
    case 9: return i % 13 === 0 ? REFUND : VALIDATE;
    case 10: return AUTH_OK;
    case 11: return i % 17 === 0 ? CANCEL : SETTLE;
    default: return VALIDATE;
  }
}

const n = 10000;
const orders = new Array(n);
for (let i = 0; i < n; i++) {
  orders[i] = new OrderFsm(i + 1, 1000 + ((i * 173 + 41) % 14000), (i * 37 + 13) % 100);
}

for (let i = 0; i < n; i++) {
  const o = orders[i];
  for (let k = 0; k < 12; k++) {
    o.dispatch(eventFor(i, k));
  }
}

const counts = new Array(9).fill(0);
let transitions = 0, ignored = 0, retries = 0, ledgerCents = 0;
for (let i = 0; i < n; i++) {
  const o = orders[i];
  counts[o.state]++;
  transitions += o.transitions;
  ignored += o.ignored;
  retries += o.retries;
  ledgerCents += o.ledgerCents;
}

console.log(
  `states: NEW=${counts[0]} VALIDATED=${counts[1]} AUTHORIZED=${counts[2]} PACKED=${counts[3]} SHIPPED=${counts[4]} SETTLED=${counts[5]} CANCELLED=${counts[6]} FAILED=${counts[7]} REFUNDED=${counts[8]}`
);
console.log(
  `totals: transitions=${transitions} ignored=${ignored} retries=${retries} ledger_cents=${ledgerCents}`
);
