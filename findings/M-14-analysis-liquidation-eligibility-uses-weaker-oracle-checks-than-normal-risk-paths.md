# M-14 Liquidation eligibility uses weaker oracle checks than normal risk paths

## Severity
Medium

## Proposed Title
Liquidators will liquidate users under weaker oracle checks when eligibility uses looser pricing than normal risk paths

## Summary
The protocol's normal borrow and withdraw risk-control paths use `get_price_with_check()`, which requires the divergence between `EMA` and `spot` to remain within tolerance. But the decision of whether liquidation may be triggered uses only `get_price()`, meaning it reads `EMA` with a staleness check but does not enforce any `EMA/spot` divergence validation.

As a result, when `spot` has already sharply rebounded or diverges significantly from `EMA`, normal risk paths will refuse to proceed because price disagreement is too large, but the liquidation path can still judge the position liquidatable based on unchecked `EMA`.

## Root Cause
- In [`market.move:1115`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/market/market.move#L1115) and [`market.move:1155`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/market/market.move#L1155), collateral and debt valuation used to trigger liquidation rely on `get_price()`.
- In [`market.move:998`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/market/market.move#L998), the close-factor bypass threshold also uses `get_price()`.
- By contrast, the normal risk-control paths at [`market.move:1198`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/market/market.move#L1198) and [`market.move:1284`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/market/market.move#L1284) explicitly use `get_price_with_check()`.

## Internal Pre-conditions
1. The position is already close to the liquidation-eligibility boundary.
2. The liquidation-eligibility path and the normal risk path use oracle checks of different strength.

## External Pre-conditions
1. EMA is still available, but the spot divergence from EMA is already large enough to fail the checked path.

## Attack Path
1. The market enters a period of poor price quality.
2. Normal borrow and withdraw paths should be blocked because the checked-price validation fails.
3. An attacker or liquidator uses the liquidation-eligibility path instead.
4. The protocol still treats the position as liquidatable and continues with liquidation.

## Impact
- During violent price moves, when `EMA` is lagging and `spot` has already recovered, a position may no longer deserve liquidation under the normal risk-control standard, yet liquidation is still allowed under stale `EMA`.
- This widens the liquidation window and compounds with H-02, where seizure quantity uses unchecked spot, producing even worse liquidation-price inconsistency.
- Liquidation bots and frontends also lose a single consistent rule set.

## Evidence
- Liquidation trigger valuation uses unchecked EMA: [`market.move:1115`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/market/market.move#L1115), [`market.move:1155`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/market/market.move#L1155)
- Close-factor bypass amount uses unchecked EMA: [`market.move:996-1000`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/market/market.move#L996)
- Normal lending safety checks use checked price: [`market.move:1197-1199`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/market/market.move#L1197), [`market.move:1283-1285`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/market/market.move#L1283)

## PoC
### Single-Finding PoC Materials
- [`pocs/m14/README.md`](../pocs/m14/README.md)
- [`pocs/m14/run.sh`](../pocs/m14/run.sh)
- [`pocs/m14/results/m14_poc.output.txt`](../pocs/m14/results/m14_poc.output.txt)
- [`pocs/m14/sources/m14_poc.move`](../pocs/m14/sources/m14_poc.move)

### Local Validation

```bash
cd pocs/m14
./run.sh
```

Local validation results:
- `m14::m14_poc::checked_path_rejects_large_ema_spot_divergence` passed
- `m14::m14_poc::liquidation_path_can_flag_position_unsafe_even_when_spot_view_has_recovered` passed

### What the PoC Proves
- The checked path rejects the price when `EMA=100, spot=140, tolerance=10%`
- If the liquidation path still values by `EMA=100`, it can judge a position with `debt=80` and `liquidation-weighted collateral=75` as liquidatable
- But under the recovered `spot=140` view, weighted collateral is already `105`, so the position is not unsafe

## Validation Status
Verified.

- Verification method: standalone Move harness + raw terminal output
- Reproduction materials directory: [`pocs/m14`](../pocs/m14)

## Detailed Reproduction Chain
The complete reproduction materials are:

- [`README.md`](../pocs/m14/README.md)
- [`Move.toml`](../pocs/m14/Move.toml)
- [`run.sh`](../pocs/m14/run.sh)
- [`results/m14_poc.output.txt`](../pocs/m14/results/m14_poc.output.txt)
- [`sources/m14_poc.move`](../pocs/m14/sources/m14_poc.move)

The following is excerpted from the corresponding PoC validation report, including the local environment, executed commands, raw output, and conclusion:

### Conclusion

The standalone Move harness confirms that:

- The checked path rejects execution when the `EMA/spot` divergence is too large
- If liquidation eligibility continues using unchecked `EMA`, it can still treat the position as liquidatable
- This proves the liquidation-trigger oracle standard is weaker than the normal borrow/withdraw risk-control standard

### Target Code Paths

- [`sui-move-contract/contracts/protocol/sources/internal/market/market.move#L1115`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/market/market.move#L1115)
- [`sui-move-contract/contracts/protocol/sources/internal/market/market.move#L1155`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/market/market.move#L1155)
- [`sui-move-contract/contracts/protocol/sources/internal/market/market.move#L1198`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/market/market.move#L1198)
- [`sui-move-contract/contracts/protocol/sources/internal/market/market.move#L1284`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/market/market.move#L1284)

Harness code:
- [`./sources/m14_poc.move`](../pocs/m14/sources/m14_poc.move)

### Local Reproduction

Script executed:
- [`run.sh`](../pocs/m14/run.sh)

Raw output:
- [`results/m14_poc.output.txt`](../pocs/m14/results/m14_poc.output.txt)

Command run:

```bash
cd pocs/m14
sui move test m14_poc --gas-limit 200000000
```

### Actual Output

```text
Running Move unit tests
[ PASS    ] m14::m14_poc::checked_path_rejects_large_ema_spot_divergence
[ PASS    ] m14::m14_poc::liquidation_path_can_flag_position_unsafe_even_when_spot_view_has_recovered
Test result: OK. Total tests: 2; passed: 2; failed: 0
```

### What the Harness Proves

- Normal execution rules reject prices with excessive divergence
- The liquidation rule can still use stale `EMA` to mark the position unsafe
- The two paths are not gated by the same risk-control rules

## Loss Estimation and Impact Amplification
This issue makes "is liquidation allowed?" and "is the normal risk path allowed?" depend on oracle checks of different strength. The result is that some positions that should not enter liquidation under current price quality can still be flagged as liquidatable. Combined with the excess-seizure problem in H-02, the impact escalates from "wrongly trigger liquidation" to "wrongly trigger liquidation and seize too much collateral."

## Mitigation
- Liquidation eligibility and close-factor-bypass evaluation should reuse the same `get_price_with_check()` standard as borrow and withdraw.
- If `EMA` must be used for conservatism, also require that `EMA/spot` divergence remains below threshold.
- Ideally model a single unified oracle policy for liquidation trigger and liquidation seize, to avoid another rule split like H-02 and M-14.
