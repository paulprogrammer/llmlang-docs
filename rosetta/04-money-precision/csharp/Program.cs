using System.Globalization;

static void RunNaiveDouble()
{
    bool feeExact = (0.10 + 0.20) == 0.30;
    double bal = 0.0;
    for (int i = 0; i < 10000; i++)
    {
        double fee = 0.10 + 0.20;
        double item = 19.90;
        double tax = item * 0.085;
        bal += fee + item + tax;
    }
    bool creditsExact = bal == 218915.0;
    long truncatedCents = (long)(bal * 100);
    for (int i = 0; i < 10000; i++)
    {
        double fee = 0.10 + 0.20;
        double item = 19.90;
        double tax = item * 0.085;
        bal -= fee + item + tax;
    }
    bool zeroExact = bal == 0.0;
    Console.WriteLine($"naive:  fee_exact={feeExact.ToString().ToLowerInvariant()} credits_exact={creditsExact.ToString().ToLowerInvariant()} truncated_cents={truncatedCents} zero_exact={zeroExact.ToString().ToLowerInvariant()}");
}

static void RunSafeDecimal()
{
    decimal fee = 0.10m + 0.20m;
    bool feeExact = fee == 0.30m;
    decimal item = 19.90m;
    decimal tax = item * 0.0850m;
    decimal inv = fee + item + tax;

    decimal bal = 0.0000m;
    for (int i = 0; i < 10000; i++)
    {
        bal += inv;
    }
    decimal afterCredits = bal;
    bool creditsExact = afterCredits == 218915.0000m;
    for (int i = 0; i < 10000; i++)
    {
        bal -= inv;
    }
    bool zeroExact = bal == 0.0000m;
    var invCulture = CultureInfo.InvariantCulture;
    Console.WriteLine($"safe:   fee_exact={feeExact.ToString().ToLowerInvariant()} credits={afterCredits.ToString("F4", invCulture)} credits_exact={creditsExact.ToString().ToLowerInvariant()} balance={bal.ToString("F4", invCulture)} zero_exact={zeroExact.ToString().ToLowerInvariant()}");
}

RunNaiveDouble();
RunSafeDecimal();
