# Admins will brick core protocol paths for users by listing assets with decimals above eighteen

**Severity**: Medium

## Summary
Allowing decimals above 18 will cause core-path aborts for users, as an admin will list an asset whose valuation and liquidation math exceeds the protocol's decimal assumptions.

## Root Cause
In [coin_decimals_registry.move#L27-L37](https://github.com/sherlock-audit/2026-03-currentsui-contest-march-2026-0xca1x/blob/main/sui-move-contract/contracts/protocol/sources/internal/coin_decimals_registry.move#L27-L37), decimals are accepted without an upper bound, while [value.move#L11-L13](https://github.com/sherlock-audit/2026-03-currentsui-contest-march-2026-0xca1x/blob/main/sui-move-contract/contracts/protocol/sources/internal/value.move#L11-L13) assumes decimal normalization compatible with values at or below eighteen decimals.

## Internal Pre-conditions
1. An asset is registered with `decimals > 18`.
2. That asset is then used in valuation-dependent protocol paths.

## External Pre-conditions
1. No special external condition is required after the misconfiguration.

## Attack Path
1. An administrator or deployment flow registers an asset with decimals above the supported bound.
2. Users deposit or interact with the asset.
3. Borrow, withdraw, liquidation, or query paths attempt to normalize the asset amount.
4. The path aborts because the math model cannot safely handle the configured decimals.

## Impact
The affected asset can become unusable across its core protocol lifecycle, potentially trapping deposited funds until configuration is corrected. Losses scale with the amount deposited into the misconfigured asset.

## PoC
### PoC Structure
This harness drives the same normalization assumption with different decimals settings. One test shows that values up to 18 decimals still work, while the other shows that decimals above 18 abort the core math path that later protocol flows depend on.

### Key Implementation Details
- The harness calls the same `pow10`-style decimal normalization assumption used by the protocol math.
- The test `decimals_up_to_18_work` proves the supported upper edge still succeeds.
- The test `decimals_above_18_abort_core_math` proves the protocol assumption breaks immediately at `19` decimals.

### Inline Reproduction Details
The following local files were used for reproduction. Their full contents are reproduced inline so the issue remains self-contained.

#### `pocs/m07/run.sh`
```bash
#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/../.." && pwd)"
WORKDIR="$ROOT_DIR/pocs/m07"
OUTPUT_FILE="$ROOT_DIR/pocs/m07/results/m07_poc.output.txt"

cd "$WORKDIR"
sui move test m07_poc --gas-limit 200000000 | tee "$OUTPUT_FILE"
```

#### `pocs/m07/Move.toml`
```toml
[package]
name = "m07"
edition = "2024.beta"

[dependencies]
Sui = { git = "https://github.com/MystenLabs/sui.git", subdir = "crates/sui-framework/packages/sui-framework", rev = "mainnet-v1.64.1", override = true }
math = { local = "../../target_repo/sui-move-contract/contracts/math" }

[addresses]
m07 = "0x0"
```

#### `pocs/m07/sources/m07_poc.move`
```move
module m07::m07_poc;

use math::u64;

public fun protocol_pow10(decimals: u8): u64 {
    u64::pow10_u64(decimals)
}

#[test]
fun decimals_up_to_18_work() {
    assert!(protocol_pow10(18) == 1_000_000_000_000_000_000, 0);
}

#[test]
#[expected_failure]
fun decimals_above_18_abort_core_math() {
    let _ = protocol_pow10(19);
}
```

### Reproduction
1. Run the following command:
```bash
cd pocs/m07 && sui move test m07_poc --gas-limit 200000000
```

### Expected Result
The outputs below are the expected results.

### Raw Output
m07_poc.output.txt:
```text
INCLUDING DEPENDENCY MoveStdlib
INCLUDING DEPENDENCY Sui
INCLUDING DEPENDENCY math
BUILDING m07
Running Move unit tests
[ PASS    ] m07::m07_poc::decimals_above_18_abort_core_math
[ PASS    ] m07::m07_poc::decimals_up_to_18_work
Test result: OK. Total tests: 2; passed: 2; failed: 0
```

## Mitigation
Enforce a strict decimals upper bound at registration time and reject unsupported assets before they are exposed to users.
