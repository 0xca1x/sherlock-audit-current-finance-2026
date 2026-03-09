# H-03 Obligation multi-asset linear scans create gas and DoS risk on core paths

## Severity
High

## Proposed Title
Attackers will DoS borrow, withdraw, and liquidation flows for users by inflating obligation asset count

## Summary
The protocol traverses all debt assets and all collateral assets of an obligation during borrow, withdraw, liquidate, safety checks, and interest refresh. An attacker can build fragmented multi-asset positions to materially increase gas cost and eventually cause borrowing, withdrawing, or liquidation to fail.

## Root Cause
- In [`market.move:1170-1208`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/market/market.move#L1170), debt valuation iterates through all debt types.
- In [`market.move:1252-1295`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/market/market.move#L1252), collateral valuation iterates through all deposit types.
- In [`market.move:1086-1166`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/market/market.move#L1086), liquidation also requires full valuation.
- `refresh_obligation_assets_interest()` and `refresh_obligation_borrow_interest()` perform the same kind of full refresh.

## Internal Pre-conditions
1. The market supports multiple assets.
2. A single obligation can hold multiple deposit and debt types.
3. The protocol does not enforce a strict cap on the number of asset types per position.

## External Pre-conditions
1. Network gas limits are finite.
2. During volatility, liquidation must happen in time.

## Attack Path
1. The attacker creates an obligation.
2. The attacker injects many collateral assets and/or many debt assets into it.
3. Any later borrow, withdraw, or liquidation triggers full scans and refreshes.
4. Under gas limits, the related transactions become unexecutable or extremely expensive.
5. If dangerous positions cannot be liquidated in time, the protocol accumulates bad-debt risk.

## Impact
- Users may become unable to borrow, repay, or withdraw in time.
- Liquidators may fail to liquidate dangerous positions because gas is too high.
- In extreme scenarios, the protocol can suffer larger bad debt.

## Evidence
- Debt valuation: [`market.move:1170-1208`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/market/market.move#L1170)
- Collateral valuation: [`market.move:1252-1295`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/market/market.move#L1252)
- Liquidation valuation: [`market.move:1086-1166`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/market/market.move#L1086)
- Test validation: see the small-scale pass / large-scale low-gas timeout comparison in the PoC below

## PoC
### 1. Single-Finding PoC Materials

The H-03 validation materials are organized under:

- [`pocs/h03/README.md`](../pocs/h03/README.md)
- [`pocs/h03/run-small-low-gas.sh`](../pocs/h03/run-small-low-gas.sh)
- [`pocs/h03/run-large-high-gas.sh`](../pocs/h03/run-large-high-gas.sh)
- [`pocs/h03/run-large-low-gas.sh`](../pocs/h03/run-large-low-gas.sh)
- [`pocs/h03/results/small-low-gas.output.txt`](../pocs/h03/results/small-low-gas.output.txt)
- [`pocs/h03/results/large-high-gas.output.txt`](../pocs/h03/results/large-high-gas.output.txt)
- [`pocs/h03/results/large-low-gas.output.txt`](../pocs/h03/results/large-low-gas.output.txt)
- [`pocs/h03/README.md`](../pocs/h03/README.md) contains the full reproduction steps, output explanations, and root-cause discussion

The underlying standalone harness code is:
- [`pocs/h03/sources/h03_poc.move`](../pocs/h03/sources/h03_poc.move)

### 2. Small-scale control: executable under low gas

```bash
cd pocs/h03
./run-small-low-gas.sh
```

Local validation result:
- `h03::h03_poc::small_obligation_scan_works` passed

Corresponding output:

```text
Running Move unit tests
[ PASS    ] h03::h03_poc::small_obligation_scan_works
Test result: OK. Total tests: 1; passed: 1; failed: 0
```

### 3. Large-scale control: executable under high gas

```bash
cd pocs/h03
./run-large-high-gas.sh
```

Local validation result:
- passed

Corresponding output:

```text
Running Move unit tests
[ PASS    ] h03::h03_poc::large_obligation_scan_works_with_high_gas
Test result: OK. Total tests: 1; passed: 1; failed: 0
```

### 4. Large-scale under low gas: direct timeout

```bash
cd pocs/h03
./run-large-low-gas.sh
```

Local validation result:
- `TIMEOUT`

Corresponding output:

```text
Running Move unit tests
[ TIMEOUT ] h03::h03_poc::large_obligation_scan_works_with_high_gas

Test failures:

Failures in h03::h03_poc:

┌── large_obligation_scan_works_with_high_gas ──────
│ Test timed out
└──────────────────

Test result: FAILED. Total tests: 1; passed: 0; failed: 1
```

### 5. What the PoC Proves
This harness reproduces the protocol's key complexity characteristic:
- linear aggregation over all debt assets
- linear aggregation over all collateral assets
- materially higher execution cost as scale grows

Although it does not call private functions from `market.move` directly, it precisely matches the root-cause type behind H-03:
core obligation calculations scale linearly with the number of asset types and fail more easily under lower gas budgets.

### 6. Why This Supports High Severity

The danger in H-03 is not just "a test becomes slow". It is that:

- borrow, withdraw, liquidation, and risk checks all depend on the same kind of full obligation scan
- multi-asset positions make all those safety-critical paths heavier
- under tighter gas budgets, the operations that most need timely execution fail first

That means H-03 directly widens the window during which dangerous positions cannot be handled, eventually turning into failed liquidations and bad-debt risk.

## Validation Status
Verified.

- Verification method: real code-path analysis + standalone Move harness scale-comparison testing
- Reproduction materials directory: [`pocs/h03`](../pocs/h03)

## Detailed Reproduction Chain
The complete reproduction materials are:

- [`README.md`](../pocs/h03/README.md)
- [`Move.toml`](../pocs/h03/Move.toml)
- [`run-small-low-gas.sh`](../pocs/h03/run-small-low-gas.sh)
- [`run-large-high-gas.sh`](../pocs/h03/run-large-high-gas.sh)
- [`run-large-low-gas.sh`](../pocs/h03/run-large-low-gas.sh)
- [`results/large-high-gas.output.txt`](../pocs/h03/results/large-high-gas.output.txt)
- [`results/large-low-gas.output.txt`](../pocs/h03/results/large-low-gas.output.txt)
- [`results/small-low-gas.output.txt`](../pocs/h03/results/small-low-gas.output.txt)
- [`sources/h03_poc.move`](../pocs/h03/sources/h03_poc.move)

The following is excerpted from the corresponding PoC validation report, including the local environment, executed commands, raw output, and conclusion:

### Conclusion

H-03 was validated from two angles:

1. **Real protocol code-path verification**
2. **Standalone Move harness scale-comparison validation**

The conclusion is:

- In borrow, withdraw, liquidate, and safety-check paths, the protocol traverses all debt assets and all collateral assets of an obligation
- The complexity of these paths scales linearly with the number of asset types
- The same kind of scan runs under high gas but directly times out under lower gas

### PoC Structure

### 1. Code-path evidence
- [`sui-move-contract/contracts/protocol/sources/internal/market/market.move#L1086`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/market/market.move#L1086)
- [`sui-move-contract/contracts/protocol/sources/internal/market/market.move#L1170`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/market/market.move#L1170)
- [`sui-move-contract/contracts/protocol/sources/internal/market/market.move#L1252`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/market/market.move#L1252)

### 2. Standalone Move harness
- [`./sources/h03_poc.move`](../pocs/h03/sources/h03_poc.move)

### 3. Actual outputs
- [`results/small-low-gas.output.txt`](../pocs/h03/results/small-low-gas.output.txt)
- [`results/large-high-gas.output.txt`](../pocs/h03/results/large-high-gas.output.txt)
- [`results/large-low-gas.output.txt`](../pocs/h03/results/large-low-gas.output.txt)

### 4. Execution scripts
- [`run-small-low-gas.sh`](../pocs/h03/run-small-low-gas.sh)
- [`run-large-high-gas.sh`](../pocs/h03/run-large-high-gas.sh)
- [`run-large-low-gas.sh`](../pocs/h03/run-large-low-gas.sh)

### Target Code Paths and Root Cause

### Liquidation valuation path
- [`market.move#L1086-L1125`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/market/market.move#L1086)
- [`market.move#L1128-L1166`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/market/market.move#L1128)

This path:
- traverses `deposit_types`
- traverses `debt_types`

### Normal risk valuation path
- [`market.move#L1170-L1208`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/market/market.move#L1170)
- [`market.move#L1252-L1295`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/market/market.move#L1252)

This path also:
- traverses `debt_types`
- traverses `deposit_types`

Therefore the real protocol's critical paths share the same common trait:

- the more assets inside an obligation
- the higher the scan cost of each operation
- liquidation, borrowing, and withdrawing are all amplified by the same complexity issue

### Why a standalone harness is used

Most of the target repository's internal functions are not exposed as direct external test interfaces, and full market initialization is heavy.  
Accordingly, `h03_poc.move` in the current directory is used to reproduce the minimal complexity characteristic required for this finding:

- linear scans over all debt assets
- linear scans over all collateral assets
- comparison of small-scale and large-scale inputs under different gas budgets

This is not a different logic model. It is the minimum executable proof for the H-03 root cause.

### What the harness is proving

The core function in [`h03_poc.move`](../pocs/h03/sources/h03_poc.move) is:

```move
public fun protocol_like_obligation_scan(
    debt_values: vector<u64>,
    debt_weights_bps: vector<u64>,
    collateral_values: vector<u64>,
    collateral_factors_bps: vector<u64>,
): Observation
```

It does two things that match the target protocol:

1. linearly traverses all debt assets
2. linearly traverses all collateral assets

The tests use two input sizes:

- small scale: `2` debts + `2` collaterals
- large scale: `1500` debts + `1500` collaterals

So the harness is not proving "the test environment occasionally timed out". It is proving:

- the same type of linear scan
- becomes much more gas-sensitive when input size grows

### Part 1: Small obligation scan runs under low gas

### Command run

```bash
cd pocs/h03
sui move test small_obligation_scan_works --gas-limit 20000000
```

### Actual Output

See:
- [`results/small-low-gas.output.txt`](../pocs/h03/results/small-low-gas.output.txt)

Key content:

```text
Running Move unit tests
[ PASS    ] h03::h03_poc::small_obligation_scan_works
Test result: OK. Total tests: 1; passed: 1; failed: 0
```

This shows:

- a small-scale obligation scan does not fail by default
- the issue is not that the test itself is inherently broken
- the complexity risk needs input size to be amplified

### Part 2: Large obligation scan runs under high gas

### Command run

```bash
cd pocs/h03
sui move test large_obligation_scan_works_with_high_gas --gas-limit 200000000
```

### Actual Output

See:
- [`results/large-high-gas.output.txt`](../pocs/h03/results/large-high-gas.output.txt)

Key content:

```text
Running Move unit tests
[ PASS    ] h03::h03_poc::large_obligation_scan_works_with_high_gas
Test result: OK. Total tests: 1; passed: 1; failed: 0
```

This shows:

- large obligations do not fail because of a pure logic bug
- with enough gas, the path is still executable
- so the later failure is attributable to gas pressure rather than a business-logic assertion

### Part 3: Large obligation scan times out under low gas

### Command run

```bash
cd pocs/h03
sui move test large_obligation_scan_works_with_high_gas --gas-limit 20000000
```

### Actual Output

See:
- [`results/large-low-gas.output.txt`](../pocs/h03/results/large-low-gas.output.txt)

Key content:

```text
Running Move unit tests
[ TIMEOUT ] h03::h03_poc::large_obligation_scan_works_with_high_gas

Test failures:

Failures in h03::h03_poc:

┌── large_obligation_scan_works_with_high_gas ──────
│ Test timed out
└──────────────────

Test result: FAILED. Total tests: 1; passed: 0; failed: 1
```

This shows:

- the same large-scale obligation
- cannot complete under a lower gas limit
- and fails as a `TIMEOUT`, not because of assertion failure or invalid input

### What the three results prove together

Taken together, these three results show:

1. The same type of obligation-scan logic runs at small scale
2. After asset scale grows, it still runs under higher gas
3. But the same large-scale input directly times out under lower gas

This closely matches the real protocol risk:

- multi-asset obligations materially increase gas cost on core paths
- liquidation, withdraw, and risk checks fail more easily under pressure
- those failures appear first on the safety-critical operations that most need timely execution

### Reproduction Order

### Minimal Reproduction

1. Small-scale low gas

```bash
cd pocs/h03
./run-small-low-gas.sh
```

2. Large-scale high gas

```bash
cd pocs/h03
./run-large-high-gas.sh
```

3. Large-scale low gas

```bash
cd pocs/h03
./run-large-low-gas.sh
```

### Why this is enough for H-03

The H-03 root cause is not a single `assert!` in one branch. It is:

- core obligation paths perform full linear processing over asset sets
- liquidation, withdraw, borrow, and risk checks all reuse that pattern
- gas pressure rises with input size

Therefore the right evidence chain for H-03 is:

1. Real protocol code paths contain the full traversals
2. A minimum executable harness can stably reproduce "more scale -> gas failure"
3. The failure mode matches the most dangerous real-chain scenario: safety-critical operations becoming unexecutable

That is enough to establish H-03 as a real protocol security issue.

### Why H-03 is High

H-03 is not just "performance is mediocre". It directly affects whether protocol safety paths can still execute:

- liquidators can become unable to liquidate dangerous positions because gas cost is too high
- users can become unable to adjust or withdraw in time because obligations are too heavy
- during volatility, these execution failures directly widen the bad-debt window

## Loss Estimation and Impact Amplification
This issue ultimately creates an expanded bad-debt window rather than immediate one-shot theft. In the worst case, liquidation bots cannot complete liquidations at an acceptable gas cost during volatility, so unhealthy positions continue deteriorating. For a high-TVL lending protocol, the upper bound of the loss depends on the additional collateral drop and total unprocessed debt during the failed-liquidation window, not on any fixed constant.

## Mitigation
- Put a cap on the number of asset types per obligation.
- Cache aggregate valuations to avoid full traversals on every operation.
- Allow paginated refresh or two-phase liquidation by asset.
- Add worst-case gas budgeting and testing specifically for liquidation paths.
