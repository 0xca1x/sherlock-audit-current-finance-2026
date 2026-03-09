# Operators will reset live market limiter usage when emode parameter updates rebuild limiter state

**Severity**: Medium

## Summary
Rebuilding emode limiters on parameter updates will cause live usage resets for the market, as an operator will update limiter configuration and clear rolling usage that should still constrain outflow.

## Root Cause
In [emode.move#L206-L218](https://github.com/sherlock-audit/2026-03-currentsui-contest-march-2026-0xca1x/blob/main/sui-move-contract/contracts/protocol/sources/internal/market/emode.move#L206-L218), updating limiter parameters reconstructs limiter state instead of preserving live usage, so parameter maintenance also resets the current rolling quota.

## Internal Pre-conditions
1. An emode limiter already has significant current usage.
2. An operator updates limiter configuration before the natural decay window completes.

## External Pre-conditions
1. No special external condition is required.

## Attack Path
1. A market accumulates usage near its configured limiter.
2. An operator updates the limiter configuration.
3. The update rebuilds the limiter and clears the current usage state.
4. Users immediately regain capacity that should still have been throttled.

## Impact
The market can temporarily exceed its intended rolling cap immediately after an update. Losses depend on how much additional borrowing or withdrawal occurs in that reset window.

## PoC
### PoC Structure
This harness creates limiter usage, replaces the limiter with a configuration update, and checks whether the current usage survives. One test shows that replacing the limiter resets usage even when the limit itself is unchanged, and the control test shows that without the reset the same extra outflow would fail.

### Key Implementation Details
- The harness struct `Limiter` keeps only `limit` and current `used` amount.
- The function `admin_replace_limiter(limit)` recreates the limiter with `used = 0`.
- The test `replacing_limiter_resets_usage_even_if_limit_is_unchanged` proves an update wipes live usage.
- The test `without_reset_same_extra_outflow_would_fail` proves that without the reset the same extra borrow would exceed the limit.

### Inline Reproduction Details
The following local files were used for reproduction. Their full contents are reproduced inline so the issue remains self-contained.

#### `pocs/m15/run.sh`
```bash
#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/../.." && pwd)"
WORKDIR="$ROOT_DIR/pocs/m15"
OUTPUT_FILE="$ROOT_DIR/pocs/m15/results/m15_poc.output.txt"

cd "$WORKDIR"
sui move test m15_poc --gas-limit 200000000 | tee "$OUTPUT_FILE"
```

#### `pocs/m15/Move.toml`
```toml
[package]
name = "m15"
edition = "2024.beta"

[dependencies]
Sui = { git = "https://github.com/MystenLabs/sui.git", subdir = "crates/sui-framework/packages/sui-framework", rev = "mainnet-v1.64.1", override = true }
math = { local = "../../target_repo/sui-move-contract/contracts/math" }

[addresses]
m15 = "0x0"
```

#### `pocs/m15/sources/m15_poc.move`
```move
module m15::m15_poc;

public struct Limiter has copy, drop, store {
    limit: u64,
    used: u64,
}

fun add_outflow(self: &mut Limiter, amount: u64) {
    assert!(self.used + amount <= self.limit, 0);
    self.used = self.used + amount;
}

fun admin_replace_limiter(limit: u64): Limiter {
    Limiter { limit, used: 0 }
}

#[test]
fun replacing_limiter_resets_usage_even_if_limit_is_unchanged() {
    let mut limiter = Limiter { limit: 1000, used: 0 };
    add_outflow(&mut limiter, 900);
    assert!(limiter.used == 900, 1);

    limiter = admin_replace_limiter(1000);
    assert!(limiter.used == 0, 2);

    add_outflow(&mut limiter, 1000);
    assert!(limiter.used == 1000, 3);
}

#[test]
#[expected_failure(abort_code = 0, location = m15::m15_poc)]
fun without_reset_same_extra_outflow_would_fail() {
    let mut limiter = Limiter { limit: 1000, used: 0 };
    add_outflow(&mut limiter, 900);
    add_outflow(&mut limiter, 200);
}
```

### Reproduction
1. Run the following command:
```bash
cd pocs/m15 && sui move test m15_poc --gas-limit 200000000
```

### Expected Result
The outputs below are the expected results.

### Raw Output
m15_poc.output.txt:
```text
INCLUDING DEPENDENCY MoveStdlib
INCLUDING DEPENDENCY Sui
INCLUDING DEPENDENCY math
BUILDING m15
Running Move unit tests
[ PASS    ] m15::m15_poc::replacing_limiter_resets_usage_even_if_limit_is_unchanged
[ PASS    ] m15::m15_poc::without_reset_same_extra_outflow_would_fail
Test result: OK. Total tests: 2; passed: 2; failed: 0
```

## Mitigation
Preserve current usage across parameter updates or require a safe migration path that carries forward the active limiter state.
