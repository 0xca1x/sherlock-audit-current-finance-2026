# M-07 No upper bound is enforced on decimals, so values above 18 can brick core valuation paths

## Severity
Medium

## Proposed Title
Admins will brick core protocol paths for users by listing assets with decimals above eighteen

## Summary
The protocol registers decimals from `CoinMetadata` but does not enforce an upper bound. Multiple core paths directly call `10u64.pow(decimals)` or `math::u64::pow10_u64(decimals)`. Once an asset has decimals above 18, these paths abort directly, making valuation, liquidation, referral-qualification tracking, and queries unusable for that asset.

## Root Cause
- In [`coin_decimals_registry.move:27-37`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/coin_decimals_registry.move#L27), no upper-bound check is enforced when registering decimals.
- In [`value.move:11-13`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/value.move#L11), core valuation uses `10u64.pow(decimals)`.
- In [`market.move:1050-1051`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/market/market.move#L1050), the liquidation-seizure path uses `math::u64::pow10_u64(decimals)`, and that helper only supports up to 18.
- Query paths such as [`query/types.move:42`](../target_repo/sui-move-contract/contracts/protocol/sources/entry_points/query/types.move#L42) also directly use `10u64.pow(decimals)`.

## Internal Pre-conditions
1. An admin registers an asset with `decimals > 18` in `CoinDecimalsRegistry`.
2. That asset reaches valuation, liquidation, query, or referral-tracking paths.

## External Pre-conditions
1. The market actually integrates a high-decimals asset, or decimals are misconfigured.

## Attack Path
1. The admin or deployment script registers a high-decimals asset.
2. Users perform borrow, withdraw, liquidate, query, or referral-related operations on that asset.
3. The protocol aborts at `pow10`.
4. The relevant core functionality for that asset becomes unusable.

## Impact
- Once a high-decimals asset is onboarded, multiple core paths fail outright.
- This is not just a query issue; liquidation and referral-qualification tracking also break.
- In a multi-asset market, this creates asset-level functional paralysis and can affect risk control and liquidation.

## Evidence
- No upper-bound validation during registration: [`coin_decimals_registry.move:27-37`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/coin_decimals_registry.move#L27)
- Core valuation: [`value.move:11-13`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/value.move#L11)
- Liquidation path: [`market.move:1050-1051`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/market/market.move#L1050)
- Query path: [`query/types.move:42`](../target_repo/sui-move-contract/contracts/protocol/sources/entry_points/query/types.move#L42)
- `pow10_u64` only supports up to 18: [`math/u64.move:6-28`](../target_repo/sui-move-contract/contracts/math/sources/u64.move#L6)

## PoC
### Single-Finding PoC Materials
- [`pocs/m07/README.md`](../pocs/m07/README.md)
- [`pocs/m07/run.sh`](../pocs/m07/run.sh)
- [`pocs/m07/results/m07_poc.output.txt`](../pocs/m07/results/m07_poc.output.txt)
- [`pocs/m07/sources/m07_poc.move`](../pocs/m07/sources/m07_poc.move)

### Local Validation

Command run:

```bash
cd pocs/m07
./run.sh
```

Local validation results:
- `m07::m07_poc::decimals_up_to_18_work` passed
- `m07::m07_poc::decimals_above_18_abort_core_math` passed (`expected_failure`)

### What the PoC Proves
- When `decimals = 18`, the core `pow10` logic still works
- When `decimals = 19`, the protocol's core exponentiation logic aborts directly

## Validation Status
Verified.

- Verification method: standalone Move harness + raw terminal output
- Reproduction materials directory: [`pocs/m07`](../pocs/m07)

## Detailed Reproduction Chain
The complete reproduction materials are:

- [`README.md`](../pocs/m07/README.md)
- [`Move.toml`](../pocs/m07/Move.toml)
- [`run.sh`](../pocs/m07/run.sh)
- [`results/m07_poc.output.txt`](../pocs/m07/results/m07_poc.output.txt)
- [`sources/m07_poc.move`](../pocs/m07/sources/m07_poc.move)

The following is excerpted from the corresponding PoC validation report, including the local environment, executed commands, raw output, and conclusion:

### Conclusion

The standalone Move harness confirms that:

- When `decimals = 18`, the protocol's `pow10_u64` still works
- When `decimals = 19`, the core math path aborts directly
- Therefore, once asset decimals exceed 18, logic such as valuation, liquidation, and queries that depends on this math path will all break

### Target Code Paths

- [`sui-move-contract/contracts/protocol/sources/internal/coin_decimals_registry.move#L27`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/coin_decimals_registry.move#L27)
- [`sui-move-contract/contracts/protocol/sources/internal/value.move#L11`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/value.move#L11)
- [`sui-move-contract/contracts/protocol/sources/internal/market/market.move#L1050`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/market/market.move#L1050)
- [`sui-move-contract/contracts/math/sources/u64.move#L6`](../target_repo/sui-move-contract/contracts/math/sources/u64.move#L6)

Harness code:
- [`./sources/m07_poc.move`](../pocs/m07/sources/m07_poc.move)

### Local Reproduction

Script executed:
- [`run.sh`](../pocs/m07/run.sh)

Raw output:
- [`results/m07_poc.output.txt`](../pocs/m07/results/m07_poc.output.txt)

Command run:

```bash
cd pocs/m07
sui move test m07_poc --gas-limit 200000000
```

### Actual Output

```text
Running Move unit tests
[ PASS    ] m07::m07_poc::decimals_above_18_abort_core_math
[ PASS    ] m07::m07_poc::decimals_up_to_18_work
Test result: OK. Total tests: 2; passed: 2; failed: 0
```

### What the Harness Proves

- Precision up to `18` decimals is still within the supported range of the current math implementation
- `19` decimals already exceeds the protocol's default numeric boundary
- The root cause is that registration does not limit decimals, not a query-layer bug in isolation

## Loss Estimation and Impact Amplification
Once an admin or operator registers an asset with `decimals > 18`, the valuation, lending, liquidation, and query paths that depend on that value all break systemically. This is not a single feature failure but a broad outage of asset-related core functionality. If users have already deposited the asset, it can create a real fund-lock window.

## Mitigation
- Enforce `decimals <= 18` when registering decimals, or migrate uniformly to safe math that supports higher precision.
- Replace all `10u64.pow(decimals)` calls with a single helper that includes explicit bounds protection.
