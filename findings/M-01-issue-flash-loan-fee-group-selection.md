# Whitelisted integrators will underpay flash-loan fees to the protocol by choosing the cheapest emode group

**Severity**: Medium

## Summary
Letting callers supply `emode_group` for flash-loan pricing will cause flash-loan fee underpayment for the protocol, as a whitelisted integrator will choose the cheapest configured group for the same asset.

## Root Cause
In [flash_loan.move#L126](https://github.com/sherlock-audit/2026-03-currentsui-contest-march-2026-0xca1x/blob/main/sui-move-contract/contracts/protocol/sources/entry_points/lending/flash_loan.move#L126) the entry accepts `emode_group` directly, and in [market.move#L810](https://github.com/sherlock-audit/2026-03-currentsui-contest-march-2026-0xca1x/blob/main/sui-move-contract/contracts/protocol/sources/internal/market/market.move#L810) the fee is read from `borrow_emode_group(emode_group)` instead of a unique asset-level fee source.

## Internal Pre-conditions
1. The same asset is listed in multiple emode groups with different flash loan fees.
2. The attacker controls or uses a whitelisted flash loan caller.

## External Pre-conditions
1. The reserve has enough liquidity to satisfy flash loans.

## Attack Path
1. The protocol configures the same asset across multiple emode groups.
2. A whitelisted integrator requests a flash loan for that asset and chooses the cheapest group.
3. The protocol charges the lower fee because it trusts the external `emode_group` input.
4. The integrator repeats the route over time and continuously underpays fees.

## Impact
The protocol loses the fee delta on every affected flash loan. The cumulative loss scales linearly with flash loan volume routed through the cheapest group.

## PoC
### PoC Structure
The reproduction reuses the protocol test `test_flash_loan_fee_different_across_groups`. The test configures the same asset across different emode groups and demonstrates that flash loan fees differ by the externally supplied group rather than by an asset-unique internal fee source.
The wrapper script runs `sui move test test_flash_loan_fee_different_across_groups --gas-limit 200000000` in the protocol package and saves stdout to `results/test_flash_loan_fee_different_across_groups.output.txt`.

### Key Implementation Details
- The protocol test `test_flash_loan_fee_different_across_groups` configures the same asset across multiple emode groups and compares the resulting flash-loan fees.
- Its purpose is to prove that fee selection depends on the externally supplied `emode_group` rather than a unique asset-level fee source.

### Inline Reproduction Details
The following local files were used for reproduction. Their full contents are reproduced inline so the issue remains self-contained.

#### `pocs/m01/run.sh`
```bash
#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/../.." && pwd)"
WORKDIR="$ROOT_DIR/target_repo/sui-move-contract/contracts/protocol"
OUTPUT_FILE="$ROOT_DIR/pocs/m01/results/test_flash_loan_fee_different_across_groups.output.txt"

cd "$WORKDIR"
sui move test test_flash_loan_fee_different_across_groups --gas-limit 200000000 | tee "$OUTPUT_FILE"
```

### Reproduction
1. Run the following command:
```bash
cd target_repo/sui-move-contract/contracts/protocol && sui move test test_flash_loan_fee_different_across_groups --gas-limit 200000000
```

### Expected Result
The outputs below are the expected results.

### Raw Output
results/test_flash_loan_fee_different_across_groups.output.txt:
```text
INCLUDING DEPENDENCY MoveStdlib
INCLUDING DEPENDENCY Pyth
INCLUDING DEPENDENCY Sui
INCLUDING DEPENDENCY TestCoin
INCLUDING DEPENDENCY Wormhole
INCLUDING DEPENDENCY math
INCLUDING DEPENDENCY x_oracle
BUILDING protocol
Running Move unit tests
[ PASS    ] protocol::emode_test::test_flash_loan_fee_different_across_groups
Test result: OK. Total tests: 1; passed: 1; failed: 0
```

## Mitigation
Price flash loans from an asset-level configuration or derive the applicable group from trusted internal state rather than an external parameter.
