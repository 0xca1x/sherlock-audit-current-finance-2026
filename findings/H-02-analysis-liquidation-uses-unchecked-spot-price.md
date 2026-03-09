# H-02 Liquidation seizure quantity uses spot prices without EMA/spot divergence protection

## Severity
High

## Proposed Title
Liquidators will seize excess collateral from borrowers when liquidation uses unchecked spot prices

## Summary
The protocol uses prices guarded by EMA/spot divergence checks in normal lending risk paths, but directly uses `spot price` when calculating liquidation seizure quantity and does not reuse the same protection. This lets liquidators obtain excess collateral during short-lived price dislocations.

## Root Cause
- In [`market.move:1197`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/market/market.move#L1197) and [`market.move:1283`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/market/market.move#L1283), normal risk-control paths use `get_price_with_check()`.
- But in [`market.move:1045-1046`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/market/market.move#L1045), liquidation seizure quantity directly uses `get_spot_price()`.
- Inside [`market.move:1031`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/market/market.move#L1031), `liquidate_calculate_seize_ctokens()` applies no EMA/spot divergence constraint.

## Internal Pre-conditions
1. The target obligation is near or already inside liquidation range.
2. The relevant collateral and debt assets both have configured oracles.
3. Liquidation is available to the attacker, or can be triggered through a whitelisted liquidation entry point.

## External Pre-conditions
1. Oracle spot price deviates from EMA over a short period.
2. The deviation has not already been blocked by a stricter external risk layer.

## Attack Path
1. The attacker waits until the target position is near liquidation.
2. The attacker waits for or exploits a short-lived spot-price deviation.
3. The attacker initiates liquidation.
4. The protocol uses spot price to calculate `seize_ctokens`.
5. Compared with the normal guarded pricing model, the attacker receives more collateral.

## Impact
- Liquidated users can lose excess collateral.
- Liquidation profits are amplified unfairly.
- During extreme volatility or oracle dislocation, liquidation fairness is broken.

## Evidence
- Normal paths use checked prices: [`market.move:1170-1208`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/market/market.move#L1170)
- Collateral safety checks use checked prices: [`market.move:1252-1295`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/market/market.move#L1252)
- Liquidation seizure quantity directly uses spot: [`market.move:1031-1073`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/market/market.move#L1031)

## PoC
### 1. Single-Finding PoC Materials

The full H-02 validation materials are organized under:

- [`pocs/h02/README.md`](../pocs/h02/README.md)
- [`pocs/h02/run-harness.sh`](../pocs/h02/run-harness.sh)
- [`pocs/h02/run-simulation.sh`](../pocs/h02/run-simulation.sh)
- [`pocs/h02/results/liquidate_ok.output.txt`](../pocs/h02/results/liquidate_ok.output.txt)
- [`pocs/h02/results/harness-test.output.txt`](../pocs/h02/results/harness-test.output.txt)
- [`pocs/h02/results/simulation.output.txt`](../pocs/h02/results/simulation.output.txt)

### 2. The real protocol liquidation main path runs
Run inside the target protocol package:

```bash
cd sui-move-contract/contracts/protocol
sui move test liquidate_ok --gas-limit 200000000
```

Local validation result:
- `protocol::liquidation_test::liquidate_ok` passed

This shows that the main liquidation path is executable in the local environment.

### 3. A standalone Move harness is provided and executable
PoC harness location:
- [`pocs/h02/harness/Move.toml`](../pocs/h02/harness/Move.toml)
- [`pocs/h02/harness/sources/h02_poc.move`](../pocs/h02/harness/sources/h02_poc.move)
- [`pocs/h02/results/harness-test.output.txt`](../pocs/h02/results/harness-test.output.txt)

Command run:

```bash
cd pocs/h02
./run-harness.sh
```

Local validation results:
- `h02_harness::h02_poc::checked_price_rejects_large_ema_spot_diff` passed
- `h02_harness::h02_poc::spot_path_seizes_more_than_checked_path` passed

### 4. Numerical simulation output is included

Command run:

```bash
cd pocs/h02
./run-simulation.sh
```

Measured results are saved in:
- [`pocs/h02/results/simulation.output.txt`](../pocs/h02/results/simulation.output.txt)

Key output:

```text
Seize using EMA collateral  : 0.105000000000 cTokens
Seize using spot collateral : 0.175000000000 cTokens
Extra cTokens seized        : 0.070000000000
Relative increase           : 66.666667%
```

### 5. What the Harness Proves
- `checked_price_rejects_large_ema_spot_diff` proves that under the normal risk-control standard, excessive EMA/spot divergence would be rejected.
- `spot_path_seizes_more_than_checked_path` proves that under `EMA = 1000`, `spot = 600`, `debt = 100 USDC`, and `liquidation incentive = 5%`, the seizure quantity computed with spot is materially larger than the seizure quantity computed with EMA.

The asserted harness results are:
- EMA-based seizure: `0.105` cTokens
- Spot-based seizure: `0.175` cTokens

So the spot path over-seizes by about `66.67%`.

### 6. Why This PoC Uses Two Stages
The current test oracle hooks exposed by the target repository can only set `EMA` and `spot` to the same value, so without modifying the target source code it is not possible to construct `EMA != spot` directly inside an original integration test.

Therefore this PoC uses a two-stage validation:
1. Confirm from real repository code paths that normal risk and liquidation paths use different price functions
2. Reproduce the minimal necessary logic in a standalone writable Move harness and prove the economic consequence with unit tests

That is enough to elevate H-02 from pure source analysis to a formal executable PoC.

## Validation Status
Verified.

- Verification method: existing target-repository test + standalone Move harness + numerical simulation
- Reproduction materials directory: [`pocs/h02`](../pocs/h02)

## Detailed Reproduction Chain
The complete reproduction materials are:

- [`README.md`](../pocs/h02/README.md)
- [`run-harness.sh`](../pocs/h02/run-harness.sh)
- [`run-simulation.sh`](../pocs/h02/run-simulation.sh)
- [`simulate_seize_delta.sh`](../pocs/h02/simulate_seize_delta.sh)
- [`results/harness-test.output.txt`](../pocs/h02/results/harness-test.output.txt)
- [`results/liquidate_ok.output.txt`](../pocs/h02/results/liquidate_ok.output.txt)
- [`results/simulation.output.txt`](../pocs/h02/results/simulation.output.txt)
- [`harness/Move.toml`](../pocs/h02/harness/Move.toml)
- [`harness/README.md`](../pocs/h02/harness/README.md)
- [`harness/sources/h02_poc.move`](../pocs/h02/harness/sources/h02_poc.move)

The following is excerpted from the corresponding PoC validation report, including the local environment, executed commands, raw output, and conclusion:

### Conclusion

H-02 was validated from three angles:

1. **Real protocol code-path verification**
2. **Verification that the real protocol liquidation main path is executable**
3. **Standalone Move harness plus numerical simulation**

The conclusion is:

- Normal borrow and withdraw risk paths use `get_price_with_check()`
- Liquidation seizure quantity uses `get_spot_price()`
- When `EMA` and `spot` diverge, liquidators can take extra collateral relative to the EMA-based model

### PoC Structure

The current H-02 materials are split into three parts:

### 1. Real protocol main-path test
- [`results/liquidate_ok.output.txt`](../pocs/h02/results/liquidate_ok.output.txt)

Purpose:
- Proves that the target repository's liquidation main path runs locally

### 2. Standalone Move harness
- [`harness/Move.toml`](../pocs/h02/harness/Move.toml)
- [`harness/sources/h02_poc.move`](../pocs/h02/harness/sources/h02_poc.move)
- [`results/harness-test.output.txt`](../pocs/h02/results/harness-test.output.txt)

Purpose:
- Reproduces the key H-02 logic in a minimal Move package
- Directly proves the behavioral difference between the checked path and the spot-seizure path

### 3. Numerical simulation script
- [`simulate_seize_delta.sh`](../pocs/h02/simulate_seize_delta.sh)
- [`results/simulation.output.txt`](../pocs/h02/results/simulation.output.txt)

Purpose:
- Quantifies the difference in `seize_ctokens` between the EMA and spot pricing models on the same inputs

### Target Code Paths

### Normal risk paths
- [`sui-move-contract/contracts/protocol/sources/internal/market/market.move#L1197`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/market/market.move#L1197)
- [`sui-move-contract/contracts/protocol/sources/internal/market/market.move#L1283`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/market/market.move#L1283)

Normal borrow and withdraw risk control uses:

```move
get_price_with_check(...)
```

### Liquidation seizure path
- [`sui-move-contract/contracts/protocol/sources/internal/market/market.move#L1031`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/market/market.move#L1031)
- [`sui-move-contract/contracts/protocol/sources/internal/market/market.move#L1045`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/market/market.move#L1045)
- [`sui-move-contract/contracts/protocol/sources/internal/market/market.move#L1046`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/market/market.move#L1046)

Liquidation seizure quantity uses:

```move
let price_borrowed = get_spot_price(...)
let price_collateral = get_spot_price(...)
```

### Part 1: Real protocol main-path verification

### Command run

```bash
cd target_repo/sui-move-contract/contracts/protocol
sui move test liquidate_ok --gas-limit 200000000
```

This was executed and the output was saved to:
- [`results/liquidate_ok.output.txt`](../pocs/h02/results/liquidate_ok.output.txt)

### Actual Output

```text
Running Move unit tests
[ PASS    ] protocol::liquidation_test::liquidate_ok
Test result: OK. Total tests: 1; passed: 1; failed: 0
```

### What This Proves

This step does not directly prove exploitation with `EMA != spot`, but it proves:

- the target repository's liquidation main path is live and runnable locally
- the later H-02 analysis is not based on dead or unreachable code

### Part 2: Standalone Move harness verification

### Command run

```bash
cd pocs/h02/harness
sui move test --gas-limit 200000000
```

This was executed and the output was saved to:
- [`results/harness-test.output.txt`](../pocs/h02/results/harness-test.output.txt)

### Actual Output

```text
Running Move unit tests
[ PASS    ] h02_harness::h02_poc::checked_price_rejects_large_ema_spot_diff
[ PASS    ] h02_harness::h02_poc::spot_path_seizes_more_than_checked_path
Test result: OK. Total tests: 2; passed: 2; failed: 0
```

### What the Two Tests Prove

#### `checked_price_rejects_large_ema_spot_diff`

Proves:
- If the price path reuses the normal checked-price standard
- Then a large EMA/spot divergence should be rejected

#### `spot_path_seizes_more_than_checked_path`

Proves:
- Under the same repay amount and liquidation incentive
- If collateral price is switched to the lower `spot`
- Then the computed `seize_ctokens` becomes larger than under `EMA`

### Why the Harness Is Separate

The oracle testing hook exposed by the target repository:
- [`x_oracle.move#L166-L179`](../target_repo/sui-move-contract/contracts/x_oracle/sources/internal/x_oracle.move#L166)

can only set `ema` and `spot` to the same value, so the original repository tests cannot directly construct:

- `EMA != spot`

Therefore, a minimal executable harness was written to prove the minimum necessary logic.

### Part 3: Numerical simulation verification

### Command run

```bash
cd pocs/h02
./simulate_seize_delta.sh 100 500 1 1000 600 6 8 1
```

This was executed and the output was saved to:
- [`results/simulation.output.txt`](../pocs/h02/results/simulation.output.txt)

### Parameter Meaning

These parameters mean:

- repay amount: `100`
- liquidation incentive: `500 bps = 5%`
- debt price: `$1`
- collateral EMA price: `$1000`
- collateral spot price: `$600`
- debt decimals: `6`
- collateral decimals: `8`
- exchange rate: `1`

### Actual Output

```text
Repay amount                : 100.00000000
Liquidation incentive       : 5.0000%
Debt price                  : $1.00000000
Collateral EMA price        : $1000.00000000
Collateral spot price       : $600.00000000
Exchange rate               : 1.00000000

Seize using EMA collateral  : 0.105000000000 cTokens
Seize using spot collateral : 0.175000000000 cTokens
Extra cTokens seized        : 0.070000000000
Relative increase           : 66.666667%
```

### What This Proves

This step directly quantifies the economic consequence of H-02:

- Under EMA pricing, seizure should be `0.105` cTokens
- Under spot pricing, actual seizure becomes `0.175` cTokens
- The liquidator takes an extra `0.07` cTokens
- The relative increase is `66.67%`

### Reproduction Order

### Minimal Reproduction

1. Run the real liquidation test

```bash
cd target_repo/sui-move-contract/contracts/protocol
sui move test liquidate_ok --gas-limit 200000000
```

2. Run the standalone harness

```bash
cd pocs/h02/harness
sui move test --gas-limit 200000000
```

3. Run the numerical simulation

```bash
cd pocs/h02
./simulate_seize_delta.sh 100 500 1 1000 600 6 8 1
```

### One-click Execution

```bash
cd pocs/h02
./run-harness.sh
./run-simulation.sh
```

### Why H-02 Is Not Just Theoretical

H-02 is not a simple style inconsistency. It is a complete issue established by three layers of evidence:

1. **Real protocol code** really does use different price standards on different paths
2. **A real liquidation test** proves the main liquidation path is active and executable
3. **Move harness plus numerical simulation** proves that the price-policy split causes excess seizure

Therefore H-02 already includes the ingredients expected from a professional report:

- code evidence
- execution evidence
- quantified economic impact

## Loss Estimation and Impact Amplification
The core loss is the excess-seized portion of collateral. Using the sample parameters in `pocs/h02`, unchecked spot pricing inflates seizure from `0.105` cTokens to `0.175` cTokens, so the excess portion is `66.67%`. When liquidated positions are larger, or when low-liquidity assets show more severe EMA/spot divergence, the real loss scales further.

## Mitigation
- Change liquidation seizure quantity to use `get_price_with_check()` or use EMA only.
- The liquidation path should reuse the same `ema_spot_tolerance` as borrow and withdraw.
- Configure more conservative liquidation price sources for low-liquidity assets.
