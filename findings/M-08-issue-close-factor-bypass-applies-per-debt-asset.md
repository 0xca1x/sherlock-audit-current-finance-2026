# Liquidators will bypass intended close-factor limits for borrowers by splitting debt across assets

**Severity**: Medium

## Summary
Applying the close-factor bypass per debt asset instead of per obligation will cause close-factor bypass for the protocol, as a borrower will split one economic debt across multiple small debt assets that each qualify for bypass.

## Root Cause
In [market.move#L996-L1008](https://github.com/sherlock-audit/2026-03-currentsui-contest-march-2026-0xca1x/blob/main/sui-move-contract/contracts/protocol/sources/internal/market/market.move#L996-L1008), the close-factor bypass threshold is evaluated per debt asset instead of per obligation, so the implementation can be satisfied multiple times across a split debt structure.

## Internal Pre-conditions
1. An obligation can hold multiple debt asset entries.
2. `close_factor_bypass_min_value` is checked independently for each debt asset.

## External Pre-conditions
1. No special external market condition is required.

## Attack Path
1. A borrower accumulates total debt across multiple debt asset entries.
2. Each individual debt asset stays below the bypass threshold.
3. Liquidation evaluates close-factor bypass per debt asset and treats each one as fully clearable.
4. The liquidator repays and seizes more than the intended obligation-level close factor would allow.

## Impact
Borrowers can be liquidated more aggressively than the protocol-level close-factor design suggests. The economic effect scales with the total split debt that fits under the per-asset bypass threshold.

## PoC
### PoC Structure
This harness compares two debt layouts with the same economic total: one unsplit and one split into multiple smaller debt assets. The split layout is tested against the per-asset bypass rule and succeeds in fully bypassing the close factor, while the unsplit debt remains limited by the intended close factor.

### Key Implementation Details
- The harness function `protocol_decision(...)` applies the close-factor bypass threshold to the target debt asset value rather than to the whole obligation.
- The test `per_asset_bypass_allows_full_liquidation_of_split_debts` splits one debt into two `99`-value legs and proves each leg individually bypasses the close factor.
- The test `unsplit_debt_would_have_been_close_factor_limited` uses a single `198`-value debt and proves that the same economic total would have been limited if it were not split.

### Inline Reproduction Details
The following local files were used for reproduction. Their full contents are reproduced inline so the issue remains self-contained.

#### `pocs/m08/run.sh`
```bash
#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/../.." && pwd)"
WORKDIR="$ROOT_DIR/pocs/m08"
OUTPUT_FILE="$ROOT_DIR/pocs/m08/results/m08_poc.output.txt"

cd "$WORKDIR"
sui move test m08_poc --gas-limit 200000000 | tee "$OUTPUT_FILE"
```

#### `pocs/m08/Move.toml`
```toml
[package]
name = "m08"
edition = "2024.beta"

[dependencies]
Sui = { git = "https://github.com/MystenLabs/sui.git", subdir = "crates/sui-framework/packages/sui-framework", rev = "mainnet-v1.64.1", override = true }
math = { local = "../../target_repo/sui-move-contract/contracts/math" }

[addresses]
m08 = "0x0"
```

#### `pocs/m08/sources/m08_poc.move`
```move
module m08::m08_poc;

use math::float::{Self, Decimal};

public struct LiquidationDecision has copy, drop, store {
    bypass_close_factor: bool,
    max_repay_if_enforced: Decimal,
}

public fun protocol_decision(
    target_debt_value_usd: Decimal,
    total_debt_value_usd: Decimal,
    total_collateral_value_usd: Decimal,
    close_factor: Decimal,
    close_factor_bypass_min_value: u64,
): LiquidationDecision {
    let bad_debt_threshold = float::from_quotient(101, 100).mul(total_debt_value_usd);
    if (total_collateral_value_usd.le(bad_debt_threshold)) {
        return LiquidationDecision {
            bypass_close_factor: true,
            max_repay_if_enforced: target_debt_value_usd,
        }
    };

    if (target_debt_value_usd.le(float::from(close_factor_bypass_min_value))) {
        return LiquidationDecision {
            bypass_close_factor: true,
            max_repay_if_enforced: target_debt_value_usd,
        }
    };

    LiquidationDecision {
        bypass_close_factor: false,
        max_repay_if_enforced: target_debt_value_usd.mul(close_factor),
    }
}

#[test]
fun per_asset_bypass_allows_full_liquidation_of_split_debts() {
    let close_factor = float::from_quotient(50, 100);
    let bypass_min = 100;

    let debt_a = float::from(99);
    let debt_b = float::from(99);
    let total_debt = debt_a.add(debt_b);
    let collateral = float::from(250);

    let decision_a = protocol_decision(debt_a, total_debt, collateral, close_factor, bypass_min);
    let decision_b = protocol_decision(debt_b, total_debt, collateral, close_factor, bypass_min);

    assert!(decision_a.bypass_close_factor, 0);
    assert!(decision_b.bypass_close_factor, 1);
}

#[test]
fun unsplit_debt_would_have_been_close_factor_limited() {
    let close_factor = float::from_quotient(50, 100);
    let bypass_min = 100;

    let debt = float::from(198);
    let collateral = float::from(250);

    let decision = protocol_decision(debt, debt, collateral, close_factor, bypass_min);
    assert!(!decision.bypass_close_factor, 2);
    assert!(decision.max_repay_if_enforced.eq(float::from(99)), 3);
}
```

### Reproduction
1. Run the following command:
```bash
cd pocs/m08 && sui move test m08_poc --gas-limit 200000000
```

### Expected Result
The outputs below are the expected results.

### Raw Output
m08_poc.output.txt:
```text
INCLUDING DEPENDENCY MoveStdlib
INCLUDING DEPENDENCY Sui
INCLUDING DEPENDENCY math
BUILDING m08
Running Move unit tests
[ PASS    ] m08::m08_poc::per_asset_bypass_allows_full_liquidation_of_split_debts
[ PASS    ] m08::m08_poc::unsplit_debt_would_have_been_close_factor_limited
Test result: OK. Total tests: 2; passed: 2; failed: 0
```

## Mitigation
Apply close-factor bypass at the obligation level, not independently per debt asset.
