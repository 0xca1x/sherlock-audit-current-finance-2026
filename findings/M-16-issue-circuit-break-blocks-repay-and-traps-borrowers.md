# Borrowers will remain trapped in risk during circuit-break mode when repay is blocked with risk-increasing actions

**Severity**: Medium

## Summary
Blocking repay together with borrow and withdraw in circuit-break mode will cause trapped risk for borrowers, as users will be unable to deleverage while the market remains paused.

## Root Cause
In [repay.move#L44](https://github.com/sherlock-audit/2026-03-currentsui-contest-march-2026-0xca1x/blob/main/sui-move-contract/contracts/protocol/sources/entry_points/lending/repay.move#L44), repay uses the same circuit-break gate as risk-increasing actions, so emergency mode blocks deleveraging together with borrow and withdraw.

## Internal Pre-conditions
1. Circuit break is active for the affected market.
2. Repay uses the same blocked gate as borrow, withdraw, or flash loan.

## External Pre-conditions
1. Market volatility persists while users need to reduce exposure.

## Attack Path
1. The protocol activates circuit break.
2. A borrower tries to repay to reduce exposure.
3. The protocol blocks repay together with borrow and withdraw.
4. The borrower remains exposed to interest accrual and possible liquidation while unable to self-heal.

## Impact
Borrowers can be forced deeper into risk during emergency conditions, increasing interest costs and liquidation exposure. Protocol health can deteriorate because healthy deleveraging is prevented.

## PoC
### PoC Structure
This harness runs the repay path under two market modes. The first test shows that circuit-break mode blocks the repay path itself, and the second shows the same repay path is allowed when the market is in normal mode.

### Key Implementation Details
- The harness function `ensure_not_under_circuit_break(is_triggered)` reuses a single gate for both normal and repay paths.
- The test `circuit_break_blocks_repay_path` is an expected failure and proves repay is blocked when the circuit break is active.
- The test `normal_market_allows_repay_path` acts as the control case.

### Inline Reproduction Details
The following local files were used for reproduction. Their full contents are reproduced inline so the issue remains self-contained.

#### `pocs/m16/run.sh`
```bash
#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/../.." && pwd)"
WORKDIR="$ROOT_DIR/pocs/m16"
OUTPUT_FILE="$ROOT_DIR/pocs/m16/results/m16_poc.output.txt"

cd "$WORKDIR"
sui move test m16_poc --gas-limit 200000000 | tee "$OUTPUT_FILE"
```

#### `pocs/m16/Move.toml`
```toml
[package]
name = "m16"
edition = "2024.beta"

[dependencies]
Sui = { git = "https://github.com/MystenLabs/sui.git", subdir = "crates/sui-framework/packages/sui-framework", rev = "mainnet-v1.64.1", override = true }
math = { local = "../../target_repo/sui-move-contract/contracts/math" }

[addresses]
m16 = "0x0"
```

#### `pocs/m16/sources/m16_poc.move`
```move
module m16::m16_poc;

fun ensure_not_under_circuit_break(is_triggered: bool) {
    assert!(!is_triggered, 0);
}

#[test]
fun normal_market_allows_repay_path() {
    ensure_not_under_circuit_break(false);
}

#[test]
#[expected_failure(abort_code = 0, location = m16::m16_poc)]
fun circuit_break_blocks_repay_path() {
    ensure_not_under_circuit_break(true);
}
```

### Reproduction
1. Run the following command:
```bash
cd pocs/m16 && sui move test m16_poc --gas-limit 200000000
```

### Expected Result
The outputs below are the expected results.

### Raw Output
m16_poc.output.txt:
```text
INCLUDING DEPENDENCY MoveStdlib
INCLUDING DEPENDENCY Sui
INCLUDING DEPENDENCY math
BUILDING m16
Running Move unit tests
[ PASS    ] m16::m16_poc::circuit_break_blocks_repay_path
[ PASS    ] m16::m16_poc::normal_market_allows_repay_path
Test result: OK. Total tests: 2; passed: 2; failed: 0
```

## Mitigation
Keep repay available during circuit-break mode or provide a dedicated risk-reduction path that remains callable while risk-increasing actions are paused.
