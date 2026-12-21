const int NEW = 0, VALIDATED = 1, AUTHORIZED = 2, PACKED = 3, SHIPPED = 4, SETTLED = 5, CANCELLED = 6, FAILED = 7, REFUNDED = 8;
const int VALIDATE = 0, AUTH_OK = 1, AUTH_DECLINE = 2, PACK = 3, SHIP = 4, SETTLE = 5, CANCEL = 6, REFUND = 7;

static int EventFor(int i, int k) => k switch
{
    0 => i % 19 == 0 ? CANCEL : VALIDATE,
    1 => i % 5 == 0 ? AUTH_DECLINE : AUTH_OK,
    2 => i % 10 == 0 ? AUTH_DECLINE : AUTH_OK,
    3 => i % 15 == 0 ? AUTH_DECLINE : PACK,
    4 => PACK,
    5 => i % 11 == 0 ? CANCEL : SHIP,
    6 => SHIP,
    7 => i % 7 == 0 ? REFUND : SETTLE,
    8 => SETTLE,
    9 => i % 13 == 0 ? REFUND : VALIDATE,
    10 => AUTH_OK,
    11 => i % 17 == 0 ? CANCEL : SETTLE,
    _ => VALIDATE
};

const int n = 10000;
var orders = new OrderRecord[n];
for (int i = 0; i < n; i++)
{
    orders[i] = new OrderRecord
    {
        Id = i + 1,
        State = NEW,
        AmountCents = 1000 + ((i * 173 + 41) % 14000),
        RiskScore = (i * 37 + 13) % 100
    };
}

for (int i = 0; i < n; i++)
{
    for (int k = 0; k < 12; k++)
    {
        orders[i].Dispatch(EventFor(i, k));
    }
}

var counts = new long[9];
long transitions = 0, ignored = 0, retries = 0, ledgerCents = 0;
for (int i = 0; i < n; i++)
{
    ref var o = ref orders[i];
    counts[o.State]++;
    transitions += o.Transitions;
    ignored += o.Ignored;
    retries += o.Retries;
    ledgerCents += o.LedgerCents;
}

Console.WriteLine($"states: NEW={counts[0]} VALIDATED={counts[1]} AUTHORIZED={counts[2]} PACKED={counts[3]} SHIPPED={counts[4]} SETTLED={counts[5]} CANCELLED={counts[6]} FAILED={counts[7]} REFUNDED={counts[8]}");
Console.WriteLine($"totals: transitions={transitions} ignored={ignored} retries={retries} ledger_cents={ledgerCents}");

struct OrderRecord
{
    public long Id;
    public int State;
    public long AmountCents;
    public long RiskScore;
    public long Retries;
    public long Transitions;
    public long Ignored;
    public long LedgerCents;

    public void Dispatch(int ev)
    {
        switch (State)
        {
            case 0: // NEW
                if (ev == 0) { State = RiskScore < 85 ? 1 : 7; Transitions++; }
                else if (ev == 6) { State = 6; Transitions++; }
                else Ignored++;
                break;
            case 1: // VALIDATED
                if (ev == 1) { State = 2; LedgerCents += AmountCents; Transitions++; }
                else if (ev == 2) { Retries++; if (Retries >= 3) State = 7; Transitions++; }
                else if (ev == 6) { State = 6; Transitions++; }
                else Ignored++;
                break;
            case 2: // AUTHORIZED
                if (ev == 3)
                {
                    if (AmountCents >= 12000 && RiskScore >= 60) { State = 6; LedgerCents -= AmountCents; }
                    else State = 3;
                    Transitions++;
                }
                else if (ev == 6) { State = 6; LedgerCents -= AmountCents; Transitions++; }
                else Ignored++;
                break;
            case 3: // PACKED
                if (ev == 4) { State = 4; Transitions++; }
                else if (ev == 6) { State = 6; LedgerCents -= AmountCents; Transitions++; }
                else Ignored++;
                break;
            case 4: // SHIPPED
                if (ev == 5) { State = 5; Transitions++; }
                else if (ev == 7) { State = 8; LedgerCents -= AmountCents; Transitions++; }
                else Ignored++;
                break;
            case 5: // SETTLED
                if (ev == 7 && AmountCents <= 5000) { State = 8; LedgerCents -= AmountCents; Transitions++; }
                else Ignored++;
                break;
            default:
                Ignored++;
                break;
        }
    }
}
