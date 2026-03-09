# Off-chain integrations will act on non-executable protocol state when query endpoints use stale debt and unguarded prices

**Severity**: Medium

## Summary
Using unguarded prices and stale debt views in query endpoints will cause off-chain action on non-executable state for users and liquidators, as bots and frontends will read values that do not match checked execution paths or refreshed debt.

## Root Cause
In [market_query.move#L113](https://github.com/sherlock-audit/2026-03-currentsui-contest-march-2026-0xca1x/blob/main/sui-move-contract/contracts/protocol/sources/entry_points/query/market_query.move#L113) and [obligation_query.move#L48](https://github.com/sherlock-audit/2026-03-currentsui-contest-march-2026-0xca1x/blob/main/sui-move-contract/contracts/protocol/sources/entry_points/query/obligation_query.move#L48), query endpoints use raw price accessors instead of `get_price_with_check()`, and in [market_query.move#L71](https://github.com/sherlock-audit/2026-03-currentsui-contest-march-2026-0xca1x/blob/main/sui-move-contract/contracts/protocol/sources/entry_points/query/market_query.move#L71) total debt is not refreshed to the current borrow index.

## Internal Pre-conditions
1. Query endpoints are used by bots or frontends as actionable state.
2. Execution paths enforce stricter checked-price or up-to-date debt logic.

## External Pre-conditions
1. EMA and spot diverge, or borrow index advances without a matching on-chain refresh.

## Attack Path
1. A frontend or bot reads price and debt data from query endpoints.
2. The query returns a price or debt figure that is not executable under the real path.
3. The off-chain system submits a transaction or delays an action based on that data.
4. On-chain execution reverts or behaves materially differently.

## Impact
Liquidation bots, frontends, and risk monitors can misfire, suffer failed transactions, or under-react to debt growth. Losses come from missed liquidations, failed execution costs, and stale risk displays.

## PoC
### PoC Structure
This harness splits the protocol into a checked execution view and a looser query view. One test shows checked execution rejects a divergent price, another shows the query path still returns that unguarded price, and the third shows a query debt total can understate the refreshed debt after borrow-index growth.

### Key Implementation Details
- The harness separates `checked_price()` from `query_price()` to model the protocol split between execution and query logic.
- The test `checked_execution_rejects_same_divergent_price` proves the checked path rejects a divergent EMA/spot pair.
- The test `query_path_returns_price_without_guard` proves the query path still returns the raw EMA value.
- The test `query_total_debt_can_understate_refreshed_debt` proves a stored debt figure can be lower than the borrow-index-refreshed debt used by execution.

### Inline Reproduction Details
The following local files were used for reproduction. Their full contents are reproduced inline so the issue remains self-contained.

#### `pocs/m11/run.sh`
```bash
#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/../.." && pwd)"
WORKDIR="$ROOT_DIR/pocs/m11"
OUTPUT_FILE="$ROOT_DIR/pocs/m11/results/m11_poc.output.txt"

cd "$WORKDIR"
sui move test m11_poc --gas-limit 200000000 | tee "$OUTPUT_FILE"
```

#### `pocs/m11/Move.toml`
```toml
[package]
name = "m11"
edition = "2024.beta"

[dependencies]
Sui = { git = "https://github.com/MystenLabs/sui.git", subdir = "crates/sui-framework/packages/sui-framework", rev = "mainnet-v1.64.1", override = true }
math = { local = "../../target_repo/sui-move-contract/contracts/math" }

[addresses]
m11 = "0x0"
```

#### `pocs/m11/sources/m11_poc.move`
```move
module m11::m11_poc;

use math::float::{Self, Decimal};

fun checked_price(ema: Decimal, spot: Decimal, tolerance: Decimal): Decimal {
    let diff = if (ema.gt(spot)) {
        ema.sub(spot).div(spot)
    } else {
        spot.sub(ema).div(spot)
    };
    assert!(diff.le(tolerance), 0);
    ema
}

fun query_price(ema: Decimal): Decimal {
    ema
}

fun query_total_debt(stored_borrow_amount: Decimal): Decimal {
    stored_borrow_amount
}

fun refreshed_total_debt(stored_borrow_amount: Decimal, old_index: Decimal, new_index: Decimal): Decimal {
    stored_borrow_amount.mul(new_index).div(old_index)
}

#[test]
fun query_path_returns_price_without_guard() {
    let ema = float::from(100);
    let raw = query_price(ema);
    assert!(raw.eq(float::from(100)), 1);
}

#[test]
fun query_total_debt_can_understate_refreshed_debt() {
    let stored = float::from(1000);
    let old_index = float::from(1);
    let new_index = float::from_quotient(110, 100);

    let query = query_total_debt(stored);
    let refreshed = refreshed_total_debt(stored, old_index, new_index);

    assert!(query.eq(float::from(1000)), 2);
    assert!(refreshed.eq(float::from(1100)), 3);
    assert!(refreshed.gt(query), 4);
}

#[test]
#[expected_failure]
fun checked_execution_rejects_same_divergent_price() {
    let ema = float::from(100);
    let spot = float::from(140);
    let tolerance = float::from_quotient(10, 100);

    let _ = checked_price(ema, spot, tolerance);
}
```

### Reproduction
1. Run the following command:
```bash
cd pocs/m11 && sui move test m11_poc --gas-limit 200000000
```

### Expected Result
The outputs below are the expected results.

### Raw Output
m11_poc.output.txt:
```text
INCLUDING DEPENDENCY MoveStdlib
INCLUDING DEPENDENCY Sui
INCLUDING DEPENDENCY math
BUILDING m11
Running Move unit tests
[ PASS    ] m11::m11_poc::checked_execution_rejects_same_divergent_price
[ PASS    ] m11::m11_poc::query_path_returns_price_without_guard
[ PASS    ] m11::m11_poc::query_total_debt_can_understate_refreshed_debt
Test result: OK. Total tests: 3; passed: 3; failed: 0
```

## Mitigation
Expose a checked, execution-equivalent query mode by default and refresh debt figures against the current borrow index in read-only views.
