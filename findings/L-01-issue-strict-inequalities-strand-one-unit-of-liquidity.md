# Callers will strand one unit of liquidity in each reserve when strict boundary checks reject exact-balance usage

**Severity**: Low

## Summary
Using strict reserve-boundary inequalities will cause one unit of stranded liquidity for reserve users, as a caller will be unable to borrow or flash-loan an amount exactly equal to available cash.

## Root Cause
In [reserve.move#L181](https://github.com/sherlock-audit/2026-03-currentsui-contest-march-2026-0xca1x/blob/main/sui-move-contract/contracts/protocol/sources/internal/market/reserve.move#L181) normal borrow uses a strict `>` comparison, and in [reserve.move#L230](https://github.com/sherlock-audit/2026-03-currentsui-contest-march-2026-0xca1x/blob/main/sui-move-contract/contracts/protocol/sources/internal/market/reserve.move#L230) flash loan uses a strict `<` comparison.

## Internal Pre-conditions
1. A reserve has exactly `amount` or `amount + 1` units of available cash.

## External Pre-conditions
1. No special external condition is required.

## Attack Path
1. A user requests a borrow or flash loan exactly equal to the available cash.
2. The strict inequality check rejects the request.
3. The user retries with one unit less and the request succeeds.

## Impact
Each reserve permanently strands one minimal unit of liquidity at the boundary. The loss is small per pool but systematic across many reserves.

## PoC
### PoC Structure
This harness executes the reserve boundary conditions directly. Two tests show that borrowing or flash-loaning exactly all available cash fails, while the third shows that borrowing one unit less succeeds. That isolates the strict-inequality dust behavior.

### Key Implementation Details
- The harness reuses the exact strict inequalities: `self.cash - self.cash_reserve > amount` for borrow and `amount < self.cash` for flash loan.
- The tests `cannot_borrow_exactly_all_available_cash` and `cannot_flash_loan_exactly_all_cash` are expected failures and prove the exact-boundary request fails.
- The test `one_unit_less_still_works` proves the same path succeeds one unit below the boundary.

### Inline Reproduction Details
The following local files were used for reproduction. Their full contents are reproduced inline so the issue remains self-contained.

#### `pocs/l01/run.sh`
```bash
#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/../.." && pwd)"
WORKDIR="$ROOT_DIR/pocs/l01"
OUTPUT_FILE="$ROOT_DIR/pocs/l01/results/l01_poc.output.txt"

cd "$WORKDIR"
sui move test l01_poc --gas-limit 200000000 | tee "$OUTPUT_FILE"
```

#### `pocs/l01/Move.toml`
```toml
[package]
name = "l01"
edition = "2024.beta"

[dependencies]
Sui = { git = "https://github.com/MystenLabs/sui.git", subdir = "crates/sui-framework/packages/sui-framework", rev = "mainnet-v1.64.1", override = true }
math = { local = "../../target_repo/sui-move-contract/contracts/math" }

[addresses]
l01 = "0x0"
```

#### `pocs/l01/sources/l01_poc.move`
```move
module l01::l01_poc;

public struct Reserve has copy, drop, store {
    cash: u64,
    cash_reserve: u64,
}

public fun new_reserve(cash: u64, cash_reserve: u64): Reserve {
    Reserve { cash, cash_reserve }
}

public fun borrow_amount(self: &Reserve, amount: u64) {
    assert!(self.cash - self.cash_reserve > amount, 0);
}

public fun flash_loan(self: &Reserve, amount: u64) {
    assert!(amount < self.cash, 1);
}

#[test]
#[expected_failure]
fun cannot_borrow_exactly_all_available_cash() {
    let reserve = new_reserve(100, 0);
    borrow_amount(&reserve, 100);
}

#[test]
#[expected_failure]
fun cannot_flash_loan_exactly_all_cash() {
    let reserve = new_reserve(100, 0);
    flash_loan(&reserve, 100);
}

#[test]
fun one_unit_less_still_works() {
    let reserve = new_reserve(100, 0);
    borrow_amount(&reserve, 99);
    flash_loan(&reserve, 99);
}
```

### Reproduction
1. Run the following command:
```bash
cd pocs/l01 && sui move test l01_poc --gas-limit 200000000
```

### Expected Result
The outputs below are the expected results.

### Raw Output
l01_poc.output.txt:
```text
INCLUDING DEPENDENCY MoveStdlib
INCLUDING DEPENDENCY Sui
INCLUDING DEPENDENCY math
BUILDING l01
Running Move unit tests
[ PASS    ] l01::l01_poc::cannot_borrow_exactly_all_available_cash
[ PASS    ] l01::l01_poc::cannot_flash_loan_exactly_all_cash
[ PASS    ] l01::l01_poc::one_unit_less_still_works
Test result: OK. Total tests: 3; passed: 3; failed: 0
```

## Mitigation
If no explicit safety buffer is intended, replace the strict inequalities with equivalent inclusive checks.
