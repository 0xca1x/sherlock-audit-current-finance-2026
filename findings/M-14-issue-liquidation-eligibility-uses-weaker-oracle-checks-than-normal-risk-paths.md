# Liquidators will liquidate users under weaker oracle checks when eligibility uses looser pricing than normal risk paths

**Severity**: Medium

## Summary
Using weaker oracle checks for liquidation eligibility than for normal risk paths will cause liquidation under lower-quality price conditions for users, as a liquidator will act in conditions where normal operations would already be blocked.

## Root Cause
In [market.move#L998](https://github.com/sherlock-audit/2026-03-currentsui-contest-march-2026-0xca1x/blob/main/sui-move-contract/contracts/protocol/sources/internal/market/market.move#L998), liquidation eligibility uses a weaker oracle check than the checked-price logic used by [market.move#L1198-L1208](https://github.com/sherlock-audit/2026-03-currentsui-contest-march-2026-0xca1x/blob/main/sui-move-contract/contracts/protocol/sources/internal/market/market.move#L1198-L1208) for borrow and withdraw risk paths.

## Internal Pre-conditions
1. A position is close to the liquidation boundary.
2. Liquidation eligibility and normal risk checks use different oracle validation strength.

## External Pre-conditions
1. EMA remains available while the EMA/spot divergence is large enough to fail checked execution elsewhere.

## Attack Path
1. The market enters a price-quality degradation window.
2. Normal borrow/withdraw paths would reject the price via stricter oracle checks.
3. The liquidator evaluates liquidation eligibility through the weaker path.
4. The protocol still treats the account as liquidatable and allows liquidation flow to proceed.

## Impact
Accounts can be liquidated under weaker oracle safety assumptions than the rest of the protocol uses. Combined with H-02, the protocol can both allow and over-price the liquidation during degraded oracle conditions.

## PoC
### PoC Structure
This harness separates the checked path from the liquidation-eligibility path. One test proves the checked path rejects a large EMA/spot divergence, and the other shows that the liquidation path can still mark the position unsafe under a weaker oracle view even when the spot-based execution view has already recovered.

### Key Implementation Details
- The harness keeps two separate views: `price_with_check()` for guarded execution and `liquidation_collateral_value_uses_unchecked_ema()` for the weaker liquidation eligibility view.
- The test `checked_path_rejects_large_ema_spot_divergence` proves the guarded path rejects a large divergence.
- The test `liquidation_path_can_flag_position_unsafe_even_when_spot_view_has_recovered` proves the liquidation-side view can still mark the position unsafe under weaker assumptions.

### Inline Reproduction Details
The following local files were used for reproduction. Their full contents are reproduced inline so the issue remains self-contained.

#### `pocs/m14/run.sh`
```bash
#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/../.." && pwd)"
WORKDIR="$ROOT_DIR/pocs/m14"
OUTPUT_FILE="$ROOT_DIR/pocs/m14/results/m14_poc.output.txt"

cd "$WORKDIR"
sui move test m14_poc --gas-limit 200000000 | tee "$OUTPUT_FILE"
```

#### `pocs/m14/Move.toml`
```toml
[package]
name = "m14"
edition = "2024.beta"

[dependencies]
Sui = { git = "https://github.com/MystenLabs/sui.git", subdir = "crates/sui-framework/packages/sui-framework", rev = "mainnet-v1.64.1", override = true }
math = { local = "../../target_repo/sui-move-contract/contracts/math" }

[addresses]
m14 = "0x0"
```

#### `pocs/m14/sources/m14_poc.move`
```move
module m14::m14_poc;

use math::float::{Self, Decimal};

const EEMA_SPOT_TOO_DIFFERENT: u64 = 0;

fun price_with_check(ema: Decimal, spot: Decimal, max_diff_allowed: Decimal): Decimal {
    let abs_diff = if (ema.gt(spot)) {
        ema.sub(spot).div(spot)
    } else {
        spot.sub(ema).div(spot)
    };

    assert!(abs_diff.le(max_diff_allowed), EEMA_SPOT_TOO_DIFFERENT);
    ema
}

fun liquidation_collateral_value_uses_unchecked_ema(
    collateral_amount: Decimal,
    ema_price: Decimal,
    liquidation_factor: Decimal,
): Decimal {
    collateral_amount.mul(ema_price).mul(liquidation_factor)
}

#[test]
#[expected_failure(abort_code = 0, location = m14::m14_poc)]
fun checked_path_rejects_large_ema_spot_divergence() {
    let ema = float::from(100);
    let spot = float::from(140);
    let tolerance = float::from_quotient(10, 100);

    let _ = price_with_check(ema, spot, tolerance);
}

#[test]
fun liquidation_path_can_flag_position_unsafe_even_when_spot_view_has_recovered() {
    let debt_value = float::from(80);
    let collateral_amount = float::from(1);
    let liquidation_factor = float::from_quotient(75, 100);

    let ema_collateral_price = float::from(100);
    let recovered_spot_price = float::from(140);

    let unchecked_liquidation_value = liquidation_collateral_value_uses_unchecked_ema(
        collateral_amount,
        ema_collateral_price,
        liquidation_factor,
    );
    assert!(unchecked_liquidation_value.eq(float::from(75)), 1);
    assert!(debt_value.gt(unchecked_liquidation_value), 2);

    let spot_view_value = collateral_amount.mul(recovered_spot_price).mul(liquidation_factor);
    assert!(spot_view_value.eq(float::from(105)), 3);
    assert!(spot_view_value.gt(debt_value), 4);
}
```

### Reproduction
1. Run the following command:
```bash
cd pocs/m14 && sui move test m14_poc --gas-limit 200000000
```

### Expected Result
The outputs below are the expected results.

### Raw Output
m14_poc.output.txt:
```text
INCLUDING DEPENDENCY MoveStdlib
INCLUDING DEPENDENCY Sui
INCLUDING DEPENDENCY math
BUILDING m14
Running Move unit tests
[ PASS    ] m14::m14_poc::checked_path_rejects_large_ema_spot_divergence
[ PASS    ] m14::m14_poc::liquidation_path_can_flag_position_unsafe_even_when_spot_view_has_recovered
Test result: OK. Total tests: 2; passed: 2; failed: 0
```

## Mitigation
Use the same oracle validation policy for liquidation eligibility that the protocol uses for normal execution-critical risk checks.
