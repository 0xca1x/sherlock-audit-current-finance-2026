# M-08 Close-factor bypass applies per debt asset and can be bypassed by debt splitting

## Severity
Medium

## Proposed Title
Liquidators will bypass intended close-factor limits for borrowers by splitting debt across assets

## Summary
During liquidation, the protocol directly skips the close-factor restriction if the USD value of the target debt asset is not greater than `close_factor_bypass_min_value`. This check is performed per individual debt asset rather than for the whole obligation. As a result, the same total debt can be split into multiple small debt assets, each of which may independently qualify for the bypass and be liquidated at 100%.

## Root Cause
- In [`market.move:996-1008`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/market/market.move#L996), the protocol calculates `debt_value` only for `target_debt_type`.
- If that single debt asset value is `<= close_factor_bypass_min_value`, the code immediately `return`s and completely skips close-factor validation.
- The logic does not consider the obligation's total debt size and does not aggregate multiple debt assets.

## Internal Pre-conditions
1. The obligation holds multiple debt assets.
2. The standalone USD value of each debt asset is not greater than `close_factor_bypass_min_value`.
3. The obligation as a whole has not reached the "near bad debt" condition where a full close-factor bypass is intended.

## External Pre-conditions
1. The market supports multiple borrowable assets.
2. Liquidators can initiate liquidation separately for each debt asset.

## Attack Path
1. The borrower splits the total debt into multiple small debt assets.
2. The value of each debt asset is kept below `close_factor_bypass_min_value`.
3. Once the position becomes liquidatable, the liquidator targets each debt asset separately.
4. The protocol skips the close factor for every targeted debt asset.
5. The total effective liquidation ratio exceeds the design-intended close factor.

## Impact
- Multi-debt positions can be over-liquidated more easily than single-debt positions.
- Borrowers can suffer different liquidation outcomes solely because of how their debt is split, which breaks fairness.
- This enlarges the liquidator's strategy surface.

## Evidence
- Per-debt-asset bypass check: [`market.move:996-1008`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/market/market.move#L996)
- Where close factor actually applies: [`market.move:1008-1013`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/market/market.move#L1008)

## PoC
### Single-Finding PoC Materials
- [`pocs/m08/README.md`](../pocs/m08/README.md)
- [`pocs/m08/run.sh`](../pocs/m08/run.sh)
- [`pocs/m08/results/m08_poc.output.txt`](../pocs/m08/results/m08_poc.output.txt)
- [`pocs/m08/sources/m08_poc.move`](../pocs/m08/sources/m08_poc.move)

### Local Validation

Command run:

```bash
cd pocs/m08
./run.sh
```

Local validation results:
- `m08::m08_poc::per_asset_bypass_allows_full_liquidation_of_split_debts` passed
- `m08::m08_poc::unsplit_debt_would_have_been_close_factor_limited` passed

### What the PoC Proves
- The same total debt is `198 USD`
- If it is a single debt asset, then under a `50%` close factor only `99 USD` can be repaid
- If it is split into two `99 USD` debt assets, each side is below `close_factor_bypass_min_value = 100`, so both can be liquidated at 100%

## Validation Status
Verified.

- Verification method: standalone Move harness + raw terminal output
- Reproduction materials directory: [`pocs/m08`](../pocs/m08)

## Detailed Reproduction Chain
The complete reproduction materials are:

- [`README.md`](../pocs/m08/README.md)
- [`Move.toml`](../pocs/m08/Move.toml)
- [`run.sh`](../pocs/m08/run.sh)
- [`results/m08_poc.output.txt`](../pocs/m08/results/m08_poc.output.txt)
- [`sources/m08_poc.move`](../pocs/m08/sources/m08_poc.move)

The following is excerpted from the corresponding PoC validation report, including the local environment, executed commands, raw output, and conclusion:

### Conclusion

The standalone Move harness confirms that:

- If total debt `198 USD` is held as a single debt asset, a `50%` close factor permits liquidation of at most `99 USD`
- If the same total debt is split into two `99 USD` debt assets, both are below `close_factor_bypass_min_value = 100`, so both can be liquidated at 100%

This shows that the close-factor bypass is decided per individual debt asset rather than per whole obligation.

### Target Code Paths

- [`sui-move-contract/contracts/protocol/sources/internal/market/market.move#L996`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/market/market.move#L996)
- [`sui-move-contract/contracts/protocol/sources/internal/market/market.move#L1008`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/market/market.move#L1008)

Harness code:
- [`./sources/m08_poc.move`](../pocs/m08/sources/m08_poc.move)

### Local Reproduction

Script executed:
- [`run.sh`](../pocs/m08/run.sh)

Raw output:
- [`results/m08_poc.output.txt`](../pocs/m08/results/m08_poc.output.txt)

Command run:

```bash
cd pocs/m08
sui move test m08_poc --gas-limit 200000000
```

### Actual Output

```text
Running Move unit tests
[ PASS    ] m08::m08_poc::per_asset_bypass_allows_full_liquidation_of_split_debts
[ PASS    ] m08::m08_poc::unsplit_debt_would_have_been_close_factor_limited
Test result: OK. Total tests: 2; passed: 2; failed: 0
```

### What the Harness Proves

- One large debt is limited by the close factor
- Multiple small debts each bypass the close factor
- Different total-debt compositions lead to completely different maximum liquidation ratios for the borrower

## Loss Estimation and Impact Amplification
The loss comes from the close-factor design being bypassed by the implementation detail of settling debts one asset at a time. An attacker can split one total debt into multiple small debt assets, each below the bypass threshold, so a single liquidation flow repays and seizes more than intended by design. The protocol and borrower loss depends on the size of the split total debt.

## Mitigation
- `close_factor_bypass_min_value` should be evaluated against total obligation debt or total liquidation value, not against each single debt asset.
- Or restrict per-asset liquidation bypasses for multiple small debt assets in the same obligation.
