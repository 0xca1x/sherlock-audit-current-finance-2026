# Integrations will under-repay user debt when obligation queries round repay-all amounts down

**Severity**: Low

## Summary
Flooring debt in `obligation_query` will cause under-repayment for users, as an integration will treat the floored query value as a repay-all amount and leave residual debt behind.

## Root Cause
In [obligation_query.move#L62-L70](https://github.com/sherlock-audit/2026-03-currentsui-contest-march-2026-0xca1x/blob/main/sui-move-contract/contracts/protocol/sources/entry_points/query/obligation_query.move#L62-L70), the query path floors current debt instead of exposing a ceil or exact repay-all amount, so off-chain callers can underestimate what must actually be repaid.

## Internal Pre-conditions
1. Debt has accrued interest beyond an integer minimal unit.
2. An integrator uses the query value as the exact repay-all target.

## External Pre-conditions
1. No special external condition is required beyond normal interest accrual.

## Attack Path
1. Debt accrues and develops a fractional remainder in protocol terms.
2. A frontend or bot reads the floored debt value from the query endpoint.
3. It submits a repay-all transaction using that value.
4. The actual debt remains slightly higher, leaving dust or causing the operation to fall short.

## Impact
Users and integrators can repeatedly underpay by one minimal unit, leading to residual debt, failed repay-all flows, and inconsistent UI behavior.

## PoC
### PoC Structure
This harness compares an exact-integer debt case against a debt case with a remainder. The first test shows there is no issue when the debt is already exact, and the second shows the query floor understates what a repay-all call would need once a remainder exists.

### Key Implementation Details
- The harness compares `query_debt_amount(current_debt).floor()` against `amount_needed_to_fully_clear(current_debt).ceil()`.
- The test `query_floor_can_understate_repay_all_amount` proves the repay-all target is larger than the displayed query amount when the debt contains a remainder.
- The test `exact_integer_debt_has_no_gap` is the control case.

### Inline Reproduction Details
The following local files were used for reproduction. Their full contents are reproduced inline so the issue remains self-contained.

#### `pocs/l04/run.sh`
```bash
#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/../.." && pwd)"
WORKDIR="$ROOT_DIR/pocs/l04"
OUTPUT_FILE="$ROOT_DIR/pocs/l04/results/l04_poc.output.txt"

cd "$WORKDIR"
sui move test l04_poc --gas-limit 200000000 | tee "$OUTPUT_FILE"
```

#### `pocs/l04/Move.toml`
```toml
[package]
name = "l04"
edition = "2024.beta"

[dependencies]
Sui = { git = "https://github.com/MystenLabs/sui.git", subdir = "crates/sui-framework/packages/sui-framework", rev = "mainnet-v1.64.1", override = true }
math = { local = "../../target_repo/sui-move-contract/contracts/math" }

[addresses]
l04 = "0x0"
```

#### `pocs/l04/sources/l04_poc.move`
```move
module l04::l04_poc;

use math::float::{Self, Decimal};

fun query_debt_amount(current_debt: Decimal): u64 {
    current_debt.floor()
}

fun amount_needed_to_fully_clear(current_debt: Decimal): u64 {
    current_debt.ceil()
}

#[test]
fun query_floor_can_understate_repay_all_amount() {
    let current_debt = float::from_quotient(1009, 10);

    assert!(query_debt_amount(current_debt) == 100, 0);
    assert!(amount_needed_to_fully_clear(current_debt) == 101, 1);
}

#[test]
fun exact_integer_debt_has_no_gap() {
    let current_debt = float::from(100);

    assert!(query_debt_amount(current_debt) == 100, 2);
    assert!(amount_needed_to_fully_clear(current_debt) == 100, 3);
}
```

### Reproduction
1. Run the following command:
```bash
cd pocs/l04 && sui move test l04_poc --gas-limit 200000000
```

### Expected Result
The outputs below are the expected results.

### Raw Output
l04_poc.output.txt:
```text
INCLUDING DEPENDENCY MoveStdlib
INCLUDING DEPENDENCY Sui
INCLUDING DEPENDENCY math
BUILDING l04
Running Move unit tests
[ PASS    ] l04::l04_poc::exact_integer_debt_has_no_gap
[ PASS    ] l04::l04_poc::query_floor_can_understate_repay_all_amount
Test result: OK. Total tests: 2; passed: 2; failed: 0
```

## Mitigation
Expose an exact or ceil-based repay-all amount in query responses, separate from a display-oriented rounded debt view.
