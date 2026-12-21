function runNaiveFloat() {
  const feeExact = 0.10 + 0.20 === 0.30;
  let bal = 0.0;
  for (let i = 0; i < 10000; i++) {
    const fee = 0.10 + 0.20;
    const item = 19.90;
    const tax = item * 0.085;
    bal += fee + item + tax;
  }
  const creditsExact = bal === 218915.0;
  const truncatedCents = Math.trunc(bal * 100);
  for (let i = 0; i < 10000; i++) {
    const fee = 0.10 + 0.20;
    const item = 19.90;
    const tax = item * 0.085;
    bal -= fee + item + tax;
  }
  const zeroExact = bal === 0.0;
  console.log(
    `naive:  fee_exact=${feeExact} credits_exact=${creditsExact} truncated_cents=${truncatedCents} zero_exact=${zeroExact}`
  );
}

function fmtFixed4(v) {
  const whole = v / 10000n;
  const frac = (v % 10000n).toString().padStart(4, "0");
  return `${whole}.${frac}`;
}

function runSafeFixed() {
  // Manual BigInt 4-decimal fixed-point because JS has no built-in decimal/money type.
  const fee = 1000n + 2000n;
  const feeExact = fee === 3000n;
  const item = 199000n;
  const tax = (item * 850n) / 10000n;
  const inv = fee + item + tax;

  let bal = 0n;
  for (let i = 0; i < 10000; i++) {
    bal += inv;
  }
  const afterCredits = bal;
  const creditsExact = afterCredits === 218915n * 10000n;
  for (let i = 0; i < 10000; i++) {
    bal -= inv;
  }
  const zeroExact = bal === 0n;
  console.log(
    `safe:   fee_exact=${feeExact} credits=${fmtFixed4(afterCredits)} credits_exact=${creditsExact} balance=${fmtFixed4(bal)} zero_exact=${zeroExact}`
  );
}

runNaiveFloat();
runSafeFixed();
