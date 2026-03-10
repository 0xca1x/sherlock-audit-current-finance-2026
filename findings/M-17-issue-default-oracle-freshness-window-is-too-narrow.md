# Users and liquidators will hit avoidable oracle-stale reverts when the protocol keeps a five-second freshness window over thirty-second Pyth data

**Severity**: Medium

## Summary
Keeping a five-second protocol freshness window over thirty-second upstream Pyth data will cause avoidable oracle-stale reverts for users and liquidators, as normal price refresh cadence can remain source-fresh while still becoming execution-stale inside the protocol.

## Root Cause
In [x_oracle.move#L63](https://github.com/sherlock-audit/2026-03-currentsui-contest-march-2026-0xca1x/blob/main/sui-move-contract/contracts/x_oracle/sources/internal/x_oracle.move#L63), `XOracle` initializes `price_delay_tolerance_ms` to `5000`, while [pyth_adaptor.move#L16](https://github.com/sherlock-audit/2026-03-currentsui-contest-march-2026-0xca1x/blob/main/sui-move-contract/contracts/x_oracle/sources/internal/pyth_adaptor.move#L16) accepts upstream Pyth prices up to thirty seconds old and [user.move#L61-L67](https://github.com/sherlock-audit/2026-03-currentsui-contest-march-2026-0xca1x/blob/main/sui-move-contract/contracts/x_oracle/sources/entry_points/user.move#L61-L67) applies the tighter protocol-side stale check to execution.

## Internal Pre-conditions
1. The deployment keeps the default `price_delay_tolerance_ms = 5000` or sets another value below the practical keeper refresh cadence.
2. Borrow, withdraw, liquidation, and query paths continue to consume protocol-side prices through `get_price()` or `get_price_with_check()`.

## External Pre-conditions
1. Oracle refreshes arrive more slowly than every five seconds but still within thirty seconds.

## Attack Path
1. A keeper refreshes the oracle price at time `t0`.
2. More than five seconds elapse, but less than thirty seconds elapse.
3. A user or liquidator submits a borrow, withdraw, liquidation, or query-dependent action.
4. The protocol rejects the action on stale-price checks even though the upstream Pyth data would still be accepted as fresh.

## Impact
Users and liquidators suffer avoidable execution failures during a window where upstream data is still fresh. The protocol loses availability exactly when market participants may need to borrow, withdraw, deleverage, or liquidate urgently. The practical loss is failed execution cost, missed liquidations, delayed deleveraging, and tighter-than-expected keeper requirements.

## PoC
### PoC Structure
The PoC has two layers. First, code review establishes that the oracle source freshness bound is thirty seconds while the protocol-side default freshness bound is five seconds. Second, a standalone Move harness reproduces both freshness checks and maps the same stale condition into borrow, withdraw, liquidation, and query path gates.

### Key Implementation Details
- The harness function `protocol_price_is_fresh(last_updated_s, now_ms)` reproduces the five-second protocol check.
- The harness function `pyth_price_is_fresh(last_updated_s, now_s)` reproduces the thirty-second upstream source check.
- `six_second_old_price_is_valid_for_pyth_but_stale_for_protocol` proves the exact mismatch.
- `stale_price_blocks_borrow_and_withdraw_paths` and `stale_price_blocks_liquidation_and_query_paths` prove the same stale condition maps into the protocol's main execution surfaces.

### Inline Reproduction Details
#### `pocs/m17/run.sh`
```bash
#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
WORKDIR="$ROOT_DIR/m17"
OUTPUT_FILE="$WORKDIR/results/m17_poc.output.txt"

cd "$WORKDIR"
sui move test --gas-limit 200000000 | tee "$OUTPUT_FILE"
```

#### `pocs/m17/Move.toml`
```toml
[package]
name = "m17"
edition = "2024.beta"

[addresses]
m17 = "0x0"
```

#### `pocs/m17/sources/oracle_staleness_poc.move`
```move
module m17::m17_poc;

const ORACLE_DELAY_TOLERANCE_MS: u64 = 5_000;
const PYTH_DELAY_TOLERANCE_S: u64 = 30;

fun protocol_price_is_fresh(last_updated_s: u64, now_ms: u64): bool {
    let age_ms = now_ms - last_updated_s * 1000;
    age_ms <= ORACLE_DELAY_TOLERANCE_MS
}

fun pyth_price_is_fresh(last_updated_s: u64, now_s: u64): bool {
    last_updated_s >= now_s - PYTH_DELAY_TOLERANCE_S && last_updated_s <= now_s
}

fun borrow_or_withdraw_path(last_updated_s: u64, now_ms: u64): bool {
    protocol_price_is_fresh(last_updated_s, now_ms)
}

fun liquidation_eligibility_path(last_updated_s: u64, now_ms: u64): bool {
    protocol_price_is_fresh(last_updated_s, now_ms)
}

fun query_path(last_updated_s: u64, now_ms: u64): bool {
    protocol_price_is_fresh(last_updated_s, now_ms)
}

#[test]
fun six_second_old_price_is_valid_for_pyth_but_stale_for_protocol() {
    let last_updated_s = 100;
    let now_s = 106;
    let now_ms = 106_000;

    assert!(pyth_price_is_fresh(last_updated_s, now_s), 1);
    assert!(!protocol_price_is_fresh(last_updated_s, now_ms), 2);
}

#[test]
fun five_second_old_price_is_still_accepted_by_protocol() {
    let last_updated_s = 100;
    let now_ms = 105_000;

    assert!(protocol_price_is_fresh(last_updated_s, now_ms), 1);
}

#[test]
fun stale_price_blocks_borrow_and_withdraw_paths() {
    let last_updated_s = 100;
    let now_ms = 106_000;

    assert!(!borrow_or_withdraw_path(last_updated_s, now_ms), 1);
}

#[test]
fun stale_price_blocks_liquidation_and_query_paths() {
    let last_updated_s = 100;
    let now_ms = 106_000;

    assert!(!liquidation_eligibility_path(last_updated_s, now_ms), 1);
    assert!(!query_path(last_updated_s, now_ms), 2);
}
```

### Reproduction
1. Run the following command:
```bash
cd pocs/m17 && ./run.sh
```

### Expected Result
All four tests should pass. The six-second-old price should remain valid for the upstream Pyth freshness model while already failing the protocol freshness model.

### Raw Output
```text
INCLUDING DEPENDENCY MoveStdlib
INCLUDING DEPENDENCY Sui
BUILDING m17
Running Move unit tests
[ PASS    ] m17::m17_poc::five_second_old_price_is_still_accepted_by_protocol
[ PASS    ] m17::m17_poc::six_second_old_price_is_valid_for_pyth_but_stale_for_protocol
[ PASS    ] m17::m17_poc::stale_price_blocks_borrow_and_withdraw_paths
[ PASS    ] m17::m17_poc::stale_price_blocks_liquidation_and_query_paths
Test result: OK. Total tests: 4; passed: 4; failed: 0
```

## Mitigation
Raise the default `price_delay_tolerance_ms` so it is not materially narrower than the accepted upstream freshness window, or enforce the same freshness policy consistently at both the adaptor and protocol-consumption layers.
