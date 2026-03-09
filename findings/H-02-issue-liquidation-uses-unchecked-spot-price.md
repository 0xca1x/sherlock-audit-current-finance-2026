# Liquidators will seize excess collateral from borrowers when liquidation uses unchecked spot prices

**Severity**: High

## Summary
Using unchecked spot prices in liquidation seizure will cause excess collateral loss for borrowers, as a liquidator will wait for an EMA/spot divergence window and trigger liquidation while `liquidate_calculate_seize_ctokens()` uses `get_spot_price()` instead of the guarded pricing path.

## Root Cause
In [market.move#L1045](https://github.com/sherlock-audit/2026-03-currentsui-contest-march-2026-0xca1x/blob/main/sui-move-contract/contracts/protocol/sources/internal/market/market.move#L1045) and [market.move#L1046](https://github.com/sherlock-audit/2026-03-currentsui-contest-march-2026-0xca1x/blob/main/sui-move-contract/contracts/protocol/sources/internal/market/market.move#L1046) liquidation seizure uses `get_spot_price()`, while normal risk checks in [market.move#L1197](https://github.com/sherlock-audit/2026-03-currentsui-contest-march-2026-0xca1x/blob/main/sui-move-contract/contracts/protocol/sources/internal/market/market.move#L1197) and [market.move#L1283](https://github.com/sherlock-audit/2026-03-currentsui-contest-march-2026-0xca1x/blob/main/sui-move-contract/contracts/protocol/sources/internal/market/market.move#L1283) use `get_price_with_check()`.

## Internal Pre-conditions
1. The target obligation is close to or inside the liquidation boundary.
2. Debt and collateral assets both have oracle configuration.
3. Liquidation is callable for the attacker or for an attacker-controlled whitelisted path.

## External Pre-conditions
1. Spot price diverges materially from EMA during a short window.

## Attack Path
1. The attacker waits until a target account is barely liquidatable.
2. The attacker monitors a short-lived EMA/spot divergence on the collateral or debt oracle.
3. The attacker triggers liquidation during that divergence window.
4. The protocol computes seized cTokens using unchecked spot price.
5. The liquidator receives more collateral than the guarded pricing model would allow.

## Impact
Borrowers lose the excess seized collateral. In the provided PoC parameters, using spot instead of guarded pricing increases seized cTokens by about 66.67%, and the excess scales with position size and oracle divergence.

## PoC
### PoC Structure
The PoC has three layers. First, the protocol test `liquidate_ok` shows that the liquidation path is live and executable in the target repository. Second, the independent Move harness recreates only the minimum logic needed for this issue: one function models the guarded price path and rejects large EMA/spot divergence, while another models the liquidation seizure path and computes seizure from spot price. The harness test `checked_price_rejects_large_ema_spot_diff` proves the guarded path rejects the divergence, and `spot_path_seizes_more_than_checked_path` proves the spot-based seizure path takes more collateral under the same repayment inputs. Third, the simulation script plugs in concrete values and quantifies the excess seizure.

### Key Implementation Details
- The harness defines `checked_price(ema_price_scaled, spot_price_scaled, max_diff_bps)` and aborts when EMA/spot divergence exceeds the allowed bound.
- It separately defines `liquidation_seize_ctokens(...)`, which computes seizure directly from the supplied collateral price without any EMA/spot guard.
- The test `checked_price_rejects_large_ema_spot_diff` proves the guarded path rejects `EMA = 1000` and `spot = 600` under a tight tolerance.
- The test `spot_path_seizes_more_than_checked_path` proves that the exact same repayment inputs produce a larger seizure when the collateral price comes from spot rather than EMA.
- The shell simulation runs `./simulate_seize_delta.sh 100 500 1 1000 600 6 8 1`, which corresponds to a `100` unit repay amount, `5%` liquidation incentive, debt price `$1`, collateral EMA `$1000`, collateral spot `$600`, debt decimals `6`, collateral decimals `8`, and exchange rate `1`.

### Inline Reproduction Details
The following local files were used for reproduction. Their full contents are reproduced inline so the issue remains self-contained.

#### `pocs/h02/run-harness.sh`
```bash
#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/../.." && pwd)"
WORKDIR="$ROOT_DIR/pocs/h02/harness"
OUTPUT_FILE="$ROOT_DIR/pocs/h02/results/harness-test.output.txt"

cd "$WORKDIR"
sui move test --gas-limit 200000000 | tee "$OUTPUT_FILE"
```

#### `pocs/h02/run-simulation.sh`
```bash
#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/../.." && pwd)"
WORKDIR="$ROOT_DIR/pocs/h02"
OUTPUT_FILE="$ROOT_DIR/pocs/h02/results/simulation.output.txt"

cd "$WORKDIR"
./simulate_seize_delta.sh 100 500 1 1000 600 6 8 1 | tee "$OUTPUT_FILE"
```

#### `pocs/h02/simulate_seize_delta.sh`
```bash
#!/usr/bin/env bash
set -euo pipefail

if [ "$#" -ne 8 ]; then
  cat <<'USAGE'
Usage:
  ./simulate_seize_delta.sh <repay_amount> <liq_incentive_bps> <debt_price> <collateral_price_ema> <collateral_price_spot> <debt_decimals> <collateral_decimals> <exchange_rate>

Example:
  ./simulate_seize_delta.sh 100 500 1 1000 600 6 8 1

Arguments:
  repay_amount            Human-readable repay amount, e.g. 100 USDC
  liq_incentive_bps       Liquidation incentive in bps, e.g. 500 = 5%
  debt_price              Debt asset price in USD
  collateral_price_ema    Collateral EMA price in USD
  collateral_price_spot   Collateral spot price in USD
  debt_decimals           Debt token decimals, e.g. 6 for USDC
  collateral_decimals     Collateral token decimals, e.g. 8 for ETH in this repo tests
  exchange_rate           cToken exchange rate, usually 1 for simple examples
USAGE
  exit 1
fi

repay_amount="$1"
liq_incentive_bps="$2"
debt_price="$3"
collateral_price_ema="$4"
collateral_price_spot="$5"
debt_decimals="$6"
collateral_decimals="$7"
exchange_rate="$8"

awk -v repay_amount="$repay_amount" \
    -v liq_incentive_bps="$liq_incentive_bps" \
    -v debt_price="$debt_price" \
    -v collateral_price_ema="$collateral_price_ema" \
    -v collateral_price_spot="$collateral_price_spot" \
    -v debt_decimals="$debt_decimals" \
    -v collateral_decimals="$collateral_decimals" \
    -v exchange_rate="$exchange_rate" '
function pow10(n,    i, v) {
  v = 1
  for (i = 0; i < n; i++) v *= 10
  return v
}
function seize_ctokens(collateral_price,    repay_base, incentive, debt_value_usd, seize_collateral, seize_ctoken) {
  repay_base = repay_amount * pow10(debt_decimals)
  incentive = 1 + (liq_incentive_bps / 10000)
  debt_value_usd = repay_amount * incentive * debt_price
  seize_collateral = debt_value_usd / collateral_price
  seize_ctoken = seize_collateral / exchange_rate
  return seize_ctoken
}
BEGIN {
  ema_ctokens = seize_ctokens(collateral_price_ema)
  spot_ctokens = seize_ctokens(collateral_price_spot)
  delta = spot_ctokens - ema_ctokens
  delta_pct = (delta / ema_ctokens) * 100

  printf("Repay amount                : %.8f\n", repay_amount)
  printf("Liquidation incentive       : %.4f%%\n", liq_incentive_bps / 100)
  printf("Debt price                  : $%.8f\n", debt_price)
  printf("Collateral EMA price        : $%.8f\n", collateral_price_ema)
  printf("Collateral spot price       : $%.8f\n", collateral_price_spot)
  printf("Exchange rate               : %.8f\n", exchange_rate)
  printf("\n")
  printf("Seize using EMA collateral  : %.12f cTokens\n", ema_ctokens)
  printf("Seize using spot collateral : %.12f cTokens\n", spot_ctokens)
  printf("Extra cTokens seized        : %.12f\n", delta)
  printf("Relative increase           : %.6f%%\n", delta_pct)
}
'
```

#### `pocs/h02/harness/Move.toml`
```toml
[package]
name = "h02_harness"
edition = "2024.beta"

[dependencies]
Sui = { git = "https://github.com/MystenLabs/sui.git", subdir = "crates/sui-framework/packages/sui-framework", rev = "mainnet-v1.64.1", override = true }
math = { local = "../../../target_repo/sui-move-contract/contracts/math" }

[addresses]
h02_harness = "0x0"
```

#### `pocs/h02/harness/sources/h02_poc.move`
```move
module h02_harness::h02_poc;

use math::float::{Self, Decimal};

const BPS_DENOMINATOR: u64 = 10_000;
const PRICE_DECIMALS: u8 = 9;

public struct Outcome has copy, drop, store {
    checked_collateral_price: Decimal,
    unchecked_spot_collateral_price: Decimal,
    ema_based_seize_ctokens: Decimal,
    spot_based_seize_ctokens: Decimal,
}

public fun checked_price(ema_price_scaled: u64, spot_price_scaled: u64, max_diff_bps: u64): Decimal {
    let ema = decimal_price(ema_price_scaled);
    let spot = decimal_price(spot_price_scaled);

    let abs_diff = if (ema.gt(spot)) {
        ema.sub(spot).div(spot)
    } else {
        spot.sub(ema).div(spot)
    };

    let max_diff_allowed = float::from_quotient(max_diff_bps, BPS_DENOMINATOR);
    assert!(abs_diff.le(max_diff_allowed), 0);
    ema
}

public fun spot_price(price_scaled: u64): Decimal {
    decimal_price(price_scaled)
}

public fun liquidation_seize_ctokens(
    repay_amount: u64,
    liquidation_incentive_bps: u64,
    debt_price_scaled: u64,
    collateral_price_scaled: u64,
    debt_decimals: u8,
    collateral_decimals: u8,
    exchange_rate: Decimal,
): Decimal {
    let debt_price = decimal_price(debt_price_scaled);
    let collateral_price = decimal_price(collateral_price_scaled);
    let actual_repay_amount = float::from(repay_amount);
    let liquidation_incentive = float::from_quotient(liquidation_incentive_bps, BPS_DENOMINATOR);

    let debt_decimals_factor = math::u64::pow10_u64(debt_decimals);
    let collateral_decimals_factor = math::u64::pow10_u64(collateral_decimals);

    let incentivised_borrow = actual_repay_amount.add(actual_repay_amount.mul(liquidation_incentive));
    let incentivised_borrow_usd = incentivised_borrow.mul(debt_price).div_u64(debt_decimals_factor);
    let seize_collaterals = incentivised_borrow_usd.div(collateral_price).mul_u64(collateral_decimals_factor);
    seize_collaterals.div(exchange_rate)
}

public fun compare_checked_vs_spot(
    repay_amount: u64,
    liquidation_incentive_bps: u64,
    debt_price_scaled: u64,
    collateral_ema_price_scaled: u64,
    collateral_spot_price_scaled: u64,
    debt_decimals: u8,
    collateral_decimals: u8,
    exchange_rate: Decimal,
    max_diff_bps: u64,
): Outcome {
    let checked_collateral_price = checked_price(collateral_ema_price_scaled, collateral_spot_price_scaled, max_diff_bps);
    let unchecked_spot_collateral_price = spot_price(collateral_spot_price_scaled);

    let ema_based_seize_ctokens = liquidation_seize_ctokens(
        repay_amount,
        liquidation_incentive_bps,
        debt_price_scaled,
        collateral_ema_price_scaled,
        debt_decimals,
        collateral_decimals,
        exchange_rate,
    );

    let spot_based_seize_ctokens = liquidation_seize_ctokens(
        repay_amount,
        liquidation_incentive_bps,
        debt_price_scaled,
        collateral_spot_price_scaled,
        debt_decimals,
        collateral_decimals,
        exchange_rate,
    );

    Outcome {
        checked_collateral_price,
        unchecked_spot_collateral_price,
        ema_based_seize_ctokens,
        spot_based_seize_ctokens,
    }
}

fun decimal_price(price_scaled: u64): Decimal {
    float::from_quotient(price_scaled, math::u64::pow10_u64(PRICE_DECIMALS))
}

#[test]
fun spot_path_seizes_more_than_checked_path() {
    let repay_amount = 100 * 10u64.pow(6);
    let liquidation_incentive_bps = 500;
    let debt_price_scaled = 1_000_000_000;
    let collateral_ema_price_scaled = 1_000_000_000_000;
    let collateral_spot_price_scaled = 600_000_000_000;
    let debt_decimals = 6;
    let collateral_decimals = 8;
    let exchange_rate = float::one();

    let out = compare_checked_vs_spot(
        repay_amount,
        liquidation_incentive_bps,
        debt_price_scaled,
        collateral_ema_price_scaled,
        collateral_spot_price_scaled,
        debt_decimals,
        collateral_decimals,
        exchange_rate,
        10_000,
    );

    assert!(out.checked_collateral_price.eq(float::from(1000)), 1);
    assert!(out.unchecked_spot_collateral_price.eq(float::from(600)), 2);
    assert!(out.spot_based_seize_ctokens.gt(out.ema_based_seize_ctokens), 3);
    assert!(out.ema_based_seize_ctokens.eq(float::from_quotient(105, 1000).mul_u64(10u64.pow(8))), 4);
    assert!(out.spot_based_seize_ctokens.eq(float::from_quotient(175, 1000).mul_u64(10u64.pow(8))), 5);
}

#[test]
#[expected_failure]
fun checked_price_rejects_large_ema_spot_diff() {
    let _ = checked_price(
        1_000_000_000_000,
        600_000_000_000,
        1000,
    );
}
```

### Reproduction
1. Protocol liquidation path:
```bash
cd target_repo/sui-move-contract/contracts/protocol && sui move test liquidate_ok --gas-limit 200000000
```
2. Independent Move harness:
```bash
cd pocs/h02/harness && sui move test --gas-limit 200000000
```
3. Numerical simulation:
```bash
cd pocs/h02 && ./simulate_seize_delta.sh 100 500 1 1000 600 6 8 1
```

### Expected Result
These results jointly show that the live protocol liquidation path is reachable, the harness reproduces the mismatch between checked pricing and spot-based seizure, and the simulation quantifies the resulting over-seizure.

### Raw Output
harness-test.output.txt:
```text
INCLUDING DEPENDENCY MoveStdlib
INCLUDING DEPENDENCY Sui
INCLUDING DEPENDENCY math
BUILDING h02_harness
Running Move unit tests
[ PASS    ] h02_harness::h02_poc::checked_price_rejects_large_ema_spot_diff
[ PASS    ] h02_harness::h02_poc::spot_path_seizes_more_than_checked_path
Test result: OK. Total tests: 2; passed: 2; failed: 0
```
liquidate_ok.output.txt:
```text
INCLUDING DEPENDENCY MoveStdlib
INCLUDING DEPENDENCY Pyth
INCLUDING DEPENDENCY Sui
INCLUDING DEPENDENCY TestCoin
INCLUDING DEPENDENCY Wormhole
INCLUDING DEPENDENCY math
INCLUDING DEPENDENCY x_oracle
BUILDING protocol
Running Move unit tests
[ PASS    ] protocol::liquidation_test::liquidate_ok
Test result: OK. Total tests: 1; passed: 1; failed: 0
```
simulation.output.txt:
```text
Repay amount                : 100.00000000
Liquidation incentive       : 5.0000%
Debt price                  : $1.00000000
Collateral EMA price        : $1000.00000000
Collateral spot price       : $600.00000000
Exchange rate               : 1.00000000

Seize using EMA collateral  : 0.105000000000 cTokens
Seize using spot collateral : 0.175000000000 cTokens
Extra cTokens seized        : 0.070000000000
Relative increase           : 66.666667%
```

## Mitigation
Reuse `get_price_with_check()` or a similarly guarded oracle policy for liquidation seizure, and do not let liquidation use a weaker pricing path than borrow/withdraw risk checks.
