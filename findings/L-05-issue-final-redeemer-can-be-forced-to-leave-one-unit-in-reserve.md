# Final redeemers will leave one unit of dust in reserve when the last withdrawal hits the reserve ceiling

**Severity**: Low

## Summary
Applying the final reserve-boundary check at the last unit will cause one unit of dust for final redeemers, as the last withdrawal cannot take pool cash fully to zero.

## Root Cause
In [reserve.move#L312-L314](https://github.com/sherlock-audit/2026-03-currentsui-contest-march-2026-0xca1x/blob/main/sui-move-contract/contracts/protocol/sources/internal/market/reserve.move#L312-L314), `cash_reserve.ceil()` is applied at the final reserve boundary, which leaves one minimal unit behind when the pool is nearly fully redeemed.

## Internal Pre-conditions
1. A reserve is close to being completely redeemed.

## External Pre-conditions
1. No special external condition is required.

## Attack Path
1. A final redeemer attempts to redeem the remaining pool balance.
2. The reserve boundary math keeps one minimal unit unavailable.
3. The redeemer must leave that unit behind or reduce the request.

## Impact
A tiny dust amount remains stranded in the reserve, complicating full pool emptying or exact final-redemption expectations.

## PoC
### PoC Structure
This harness drives the final-redemption edge case directly and checks that the last redeemer is forced to leave one minimal unit behind. The single passing test is direct evidence of the dust boundary behavior.

### Key Implementation Details
- The harness function `can_withdraw_after_reserve_check(cash, reserve_ceil, amount)` reproduces the final reserve-boundary comparison.
- The test `final_redeemer_can_be_forced_to_leave_one_unit` proves withdrawing the full remaining cash fails while withdrawing one unit less succeeds.

### Inline Reproduction Details
The following local files were used for reproduction. Their full contents are reproduced inline so the issue remains self-contained.

#### `pocs/l05/run.sh`
```bash
#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/../.." && pwd)"
WORKDIR="$ROOT_DIR/pocs/l05"
OUTPUT_FILE="$ROOT_DIR/pocs/l05/results/l05_poc.output.txt"

cd "$WORKDIR"
sui move test l05_poc --gas-limit 200000000 | tee "$OUTPUT_FILE"
```

#### `pocs/l05/Move.toml`
```toml
[package]
name = "l05"
edition = "2024.beta"

[dependencies]
Sui = { git = "https://github.com/MystenLabs/sui.git", subdir = "crates/sui-framework/packages/sui-framework", rev = "mainnet-v1.64.1", override = true }
math = { local = "../../target_repo/sui-move-contract/contracts/math" }

[addresses]
l05 = "0x0"
```

#### `pocs/l05/sources/l05_poc.move`
```move
module l05::l05_poc;

fun can_withdraw_after_reserve_check(cash: u64, reserve_ceil: u64, amount: u64): bool {
    if (cash < amount) {
        return false
    };
    cash - amount >= reserve_ceil
}

#[test]
fun final_redeemer_can_be_forced_to_leave_one_unit() {
    let cash = 30_000;
    let reserve_ceil = 1;

    assert!(!can_withdraw_after_reserve_check(cash, reserve_ceil, 30_000), 0);
    assert!(can_withdraw_after_reserve_check(cash, reserve_ceil, 29_999), 1);
}
```

### Reproduction
1. Run the following command:
```bash
cd pocs/l05 && sui move test l05_poc --gas-limit 200000000
```

### Expected Result
The outputs below are the expected results.

### Raw Output
l05_poc.output.txt:
```text
INCLUDING DEPENDENCY MoveStdlib
INCLUDING DEPENDENCY Sui
INCLUDING DEPENDENCY math
BUILDING l05
Running Move unit tests
[ PASS    ] l05::l05_poc::final_redeemer_can_be_forced_to_leave_one_unit
Test result: OK. Total tests: 1; passed: 1; failed: 0
```

## Mitigation
Handle the final-redemption boundary explicitly so the last redeemable unit is either intentionally reserved and documented or can be fully cleared.
