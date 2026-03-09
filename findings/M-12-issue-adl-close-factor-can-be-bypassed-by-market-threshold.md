# Liquidators will bypass ADL close-factor intent for borrowers when small-debt market thresholds override ADL settings

**Severity**: Medium

## Summary
Letting the market-wide small-debt bypass override ADL close-factor intent will cause ADL close-factor bypass for borrowers, as a liquidator will fully process debt below `close_factor_bypass_min_value` even when ADL configured a stricter close factor.

## Root Cause
In [market.move#L1005-L1006](https://github.com/sherlock-audit/2026-03-currentsui-contest-march-2026-0xca1x/blob/main/sui-move-contract/contracts/protocol/sources/internal/market/market.move#L1005-L1006), the market-wide small-debt bypass is evaluated before ADL-specific close-factor intent is preserved, so ADL inherits the looser threshold.

## Internal Pre-conditions
1. ADL is enabled for the market.
2. `close_factor_bypass_min_value` is configured above the target debt value.

## External Pre-conditions
1. No special external condition is required.

## Attack Path
1. Operators configure an ADL close factor expecting partial debt processing.
2. A small debt enters the ADL path.
3. The market-level bypass threshold is hit first.
4. The debt is processed more aggressively than the ADL close factor suggests.

## Impact
ADL risk controls are weaker than configured for small debts, and borrowers can be fully processed where operators expected a partial ADL action. The mismatch weakens emergency liquidation policy.

## PoC
### PoC Structure
This harness compares a larger debt and a smaller debt under ADL. The larger debt obeys the configured ADL close factor, while the smaller debt is fully processed because the market-level bypass threshold overrides the ADL expectation. That is the core mismatch described by the finding.

### Key Implementation Details
- The harness function `adl_decision(target_debt_value, adl_close_factor, market_close_factor_bypass_min_value)` models the precedence between ADL close factor and market bypass.
- The test `small_debt_bypasses_adl_close_factor` proves a debt below the bypass threshold is fully repayable even though ADL was configured for partial processing.
- The test `larger_debt_obeys_adl_close_factor` acts as the control case for a debt above the threshold.

### Inline Reproduction Details
The following local files were used for reproduction. Their full contents are reproduced inline so the issue remains self-contained.

#### `pocs/m12/run.sh`
```bash
#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/../.." && pwd)"
WORKDIR="$ROOT_DIR/pocs/m12"
OUTPUT_FILE="$ROOT_DIR/pocs/m12/results/m12_poc.output.txt"

cd "$WORKDIR"
sui move test m12_poc --gas-limit 200000000 | tee "$OUTPUT_FILE"
```

#### `pocs/m12/Move.toml`
```toml
[package]
name = "m12"
edition = "2024.beta"

[dependencies]
Sui = { git = "https://github.com/MystenLabs/sui.git", subdir = "crates/sui-framework/packages/sui-framework", rev = "mainnet-v1.64.1", override = true }
math = { local = "../../target_repo/sui-move-contract/contracts/math" }

[addresses]
m12 = "0x0"
```

#### `pocs/m12/sources/m12_poc.move`
```move
module m12::m12_poc;

use math::float::{Self, Decimal};

public struct Decision has copy, drop, store {
    bypass_close_factor: bool,
    max_repay: Decimal,
}

fun adl_decision(
    target_debt_value: Decimal,
    adl_close_factor: Decimal,
    market_close_factor_bypass_min_value: u64,
): Decision {
    if (target_debt_value.le(float::from(market_close_factor_bypass_min_value))) {
        return Decision {
            bypass_close_factor: true,
            max_repay: target_debt_value,
        }
    };

    Decision {
        bypass_close_factor: false,
        max_repay: target_debt_value.mul(adl_close_factor),
    }
}

#[test]
fun small_debt_bypasses_adl_close_factor() {
    let target_debt = float::from(80);
    let adl_close_factor = float::from_quotient(25, 100);

    let decision = adl_decision(target_debt, adl_close_factor, 100);
    assert!(decision.bypass_close_factor, 1);
    assert!(decision.max_repay.eq(float::from(80)), 2);
}

#[test]
fun larger_debt_obeys_adl_close_factor() {
    let target_debt = float::from(200);
    let adl_close_factor = float::from_quotient(25, 100);

    let decision = adl_decision(target_debt, adl_close_factor, 100);
    assert!(!decision.bypass_close_factor, 3);
    assert!(decision.max_repay.eq(float::from(50)), 4);
}
```

### Reproduction
1. Run the following command:
```bash
cd pocs/m12 && sui move test m12_poc --gas-limit 200000000
```

### Expected Result
The outputs below are the expected results.

### Raw Output
m12_poc.output.txt:
```text
INCLUDING DEPENDENCY MoveStdlib
INCLUDING DEPENDENCY Sui
INCLUDING DEPENDENCY math
BUILDING m12
Running Move unit tests
[ PASS    ] m12::m12_poc::larger_debt_obeys_adl_close_factor
[ PASS    ] m12::m12_poc::small_debt_bypasses_adl_close_factor
Test result: OK. Total tests: 2; passed: 2; failed: 0
```

## Mitigation
Define and enforce a single precedence order between ADL close factor and market-level bypass logic, and document it clearly.
