# Attackers will DoS borrow, withdraw, and liquidation flows for users by inflating obligation asset count

**Severity**: High

## Summary
Linearly scanning every debt asset and collateral asset in core obligation paths will cause borrow, withdraw, and liquidation DoS for users and liquidators, as an attacker will create large multi-asset obligations that push safety-critical paths past practical gas limits.

## Root Cause
In [market.move#L1086](https://github.com/sherlock-audit/2026-03-currentsui-contest-march-2026-0xca1x/blob/main/sui-move-contract/contracts/protocol/sources/internal/market/market.move#L1086), [market.move#L1170](https://github.com/sherlock-audit/2026-03-currentsui-contest-march-2026-0xca1x/blob/main/sui-move-contract/contracts/protocol/sources/internal/market/market.move#L1170), and [market.move#L1252](https://github.com/sherlock-audit/2026-03-currentsui-contest-march-2026-0xca1x/blob/main/sui-move-contract/contracts/protocol/sources/internal/market/market.move#L1252), the protocol linearly iterates over obligation debt and deposit type vectors instead of bounding or paging the work.

## Internal Pre-conditions
1. A single obligation can accumulate many debt and collateral asset types.
2. Core risk and liquidation paths must scan all assets in that obligation.

## External Pre-conditions
1. Gas budget is limited relative to the obligation size, which is realistic during stressed conditions.

## Attack Path
1. A user accumulates a large number of debt and collateral asset entries in one obligation.
2. The protocol later runs borrow, withdraw, or liquidation checks against that obligation.
3. The full obligation scan consumes materially more gas than smaller obligations.
4. At lower gas limits or in stressed conditions, the safety-critical path times out or becomes uneconomic to execute.

## Impact
The protocol can fail to liquidate unhealthy accounts in time, allowing bad debt windows to widen. Losses are bounded by the unhealthy debt that remains unresolved while liquidation paths are priced out or time out.

## PoC
### PoC Structure
The PoC is a minimal harness that reproduces the protocol’s linear scan characteristic instead of rebuilding the full market. It constructs one small obligation and one large obligation, then runs the same scan logic under different gas limits. `small_obligation_scan_works` proves the logic itself is valid, `large_obligation_scan_works_with_high_gas` shows the large case still succeeds when enough gas is available, and the same large test times out at a lower gas limit. That isolates the issue as size-driven gas exhaustion rather than a failed business assertion.

### Key Implementation Details
- The harness function `protocol_like_obligation_scan(...)` performs the same kind of linear work the protocol does: one full loop over debt assets and one full loop over collateral assets.
- The test `small_obligation_scan_works` uses only `2` debt assets and `2` collateral assets and proves the logic itself is valid.
- The test `large_obligation_scan_works_with_high_gas` uses `1500` debt assets and `1500` collateral assets and proves the same logic still succeeds when enough gas is supplied.
- The same `large_obligation_scan_works_with_high_gas` test is rerun under a lower gas budget, where it times out. This isolates the issue as gas exhaustion caused by input size.

### Inline Reproduction Details
The following local files were used for reproduction. Their full contents are reproduced inline so the issue remains self-contained.

#### `pocs/h03/run-small-low-gas.sh`
```bash
#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/../.." && pwd)"
WORKDIR="$ROOT_DIR/pocs/h03"
OUTPUT_FILE="$ROOT_DIR/pocs/h03/results/small-low-gas.output.txt"

cd "$WORKDIR"
sui move test small_obligation_scan_works --gas-limit 20000000 | tee "$OUTPUT_FILE"
```

#### `pocs/h03/run-large-high-gas.sh`
```bash
#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/../.." && pwd)"
WORKDIR="$ROOT_DIR/pocs/h03"
OUTPUT_FILE="$ROOT_DIR/pocs/h03/results/large-high-gas.output.txt"

cd "$WORKDIR"
sui move test large_obligation_scan_works_with_high_gas --gas-limit 200000000 | tee "$OUTPUT_FILE"
```

#### `pocs/h03/run-large-low-gas.sh`
```bash
#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/../.." && pwd)"
WORKDIR="$ROOT_DIR/pocs/h03"
OUTPUT_FILE="$ROOT_DIR/pocs/h03/results/large-low-gas.output.txt"

cd "$WORKDIR"
sui move test large_obligation_scan_works_with_high_gas --gas-limit 20000000 | tee "$OUTPUT_FILE"
```

#### `pocs/h03/Move.toml`
```toml
[package]
name = "h03"
edition = "2024.beta"

[dependencies]
Sui = { git = "https://github.com/MystenLabs/sui.git", subdir = "crates/sui-framework/packages/sui-framework", rev = "mainnet-v1.64.1", override = true }
math = { local = "../../target_repo/sui-move-contract/contracts/math" }

[addresses]
h03 = "0x0"
```

#### `pocs/h03/sources/h03_poc.move`
```move
module h03::h03_poc;

use math::float::{Self, Decimal};

public struct Observation has copy, drop, store {
    debt_asset_count: u64,
    collateral_asset_count: u64,
    combined_score: Decimal,
}

public fun protocol_like_obligation_scan(
    debt_values: vector<u64>,
    debt_weights_bps: vector<u64>,
    collateral_values: vector<u64>,
    collateral_factors_bps: vector<u64>,
): Observation {
    assert!(debt_values.length() == debt_weights_bps.length(), 0);
    assert!(collateral_values.length() == collateral_factors_bps.length(), 1);

    let weighted_debt = scan_weighted(debt_values, debt_weights_bps);
    let weighted_collateral = scan_weighted(collateral_values, collateral_factors_bps);

    Observation {
        debt_asset_count: debt_weights_bps.length(),
        collateral_asset_count: collateral_factors_bps.length(),
        combined_score: weighted_collateral.sub(weighted_debt),
    }
}

fun scan_weighted(values: vector<u64>, weights_bps: vector<u64>): Decimal {
    let mut total = float::zero();
    let (mut i, n) = (0, values.length());

    while (i < n) {
        let value = *values.borrow(i);
        let weight = *weights_bps.borrow(i);
        let weighted = float::from(value).mul(float::from_quotient(weight, 10_000));
        total = total.add(weighted);
        i = i + 1;
    };

    total
}

public fun make_values(n: u64, base: u64): vector<u64> {
    let mut out = vector[];
    let mut i = 0;
    while (i < n) {
        out.push_back(base + i);
        i = i + 1;
    };
    out
}

public fun make_constant_weights(n: u64, weight_bps: u64): vector<u64> {
    let mut out = vector[];
    let mut i = 0;
    while (i < n) {
        out.push_back(weight_bps);
        i = i + 1;
    };
    out
}

#[test]
fun small_obligation_scan_works() {
    let debts = make_values(2, 100);
    let debt_weights = make_constant_weights(2, 11_000);
    let collaterals = make_values(2, 300);
    let collateral_factors = make_constant_weights(2, 7_000);

    let out = protocol_like_obligation_scan(debts, debt_weights, collaterals, collateral_factors);
    assert!(out.debt_asset_count == 2, 2);
    assert!(out.collateral_asset_count == 2, 3);
}

#[test]
fun large_obligation_scan_works_with_high_gas() {
    let debts = make_values(1500, 100);
    let debt_weights = make_constant_weights(1500, 11_000);
    let collaterals = make_values(1500, 3000);
    let collateral_factors = make_constant_weights(1500, 7_000);

    let out = protocol_like_obligation_scan(debts, debt_weights, collaterals, collateral_factors);
    assert!(out.debt_asset_count == 1500, 4);
    assert!(out.collateral_asset_count == 1500, 5);
}
```

### Reproduction
1. Small obligation / low gas:
```bash
cd pocs/h03 && sui move test small_obligation_scan_works --gas-limit 20000000
```
2. Large obligation / high gas:
```bash
cd pocs/h03 && sui move test large_obligation_scan_works_with_high_gas --gas-limit 200000000
```
3. Large obligation / low gas:
```bash
cd pocs/h03 && sui move test large_obligation_scan_works_with_high_gas --gas-limit 20000000
```

### Expected Result
These results jointly show a gas-driven scalability failure: the same logic is valid, but the large case only remains executable at the higher gas budget.

### Raw Output
large-high-gas.output.txt:
```text
INCLUDING DEPENDENCY MoveStdlib
INCLUDING DEPENDENCY Sui
INCLUDING DEPENDENCY math
BUILDING h03
Running Move unit tests
[ PASS    ] h03::h03_poc::large_obligation_scan_works_with_high_gas
Test result: OK. Total tests: 1; passed: 1; failed: 0
```
large-low-gas.output.txt:
```text
INCLUDING DEPENDENCY MoveStdlib
INCLUDING DEPENDENCY Sui
INCLUDING DEPENDENCY math
BUILDING h03
Running Move unit tests
[ TIMEOUT ] h03::h03_poc::large_obligation_scan_works_with_high_gas

Test failures:

Failures in h03::h03_poc:

┌── large_obligation_scan_works_with_high_gas ──────
│ Test timed out
└──────────────────

Test result: FAILED. Total tests: 1; passed: 0; failed: 1
```
small-low-gas.output.txt:
```text
INCLUDING DEPENDENCY MoveStdlib
INCLUDING DEPENDENCY Sui
INCLUDING DEPENDENCY math
BUILDING h03
Running Move unit tests
[ PASS    ] h03::h03_poc::small_obligation_scan_works
Test result: OK. Total tests: 1; passed: 1; failed: 0
```

## Mitigation
Cap the number of asset types per obligation, cache aggregate valuations, or redesign the core paths so they do not require full linear scans on every safety-critical transaction.
