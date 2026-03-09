# M-10 Asset onboarding is non-atomic and can lock user funds if decimals or oracle are missing

## Severity
Medium

## Proposed Title
Admins will lock user funds during asset rollout when onboarding is split from decimals and oracle setup

## Summary
Asset onboarding requires multiple separate steps: `onboard_new_asset`, `onboard_asset_to_emode_group`, `register_decimals`, and oracle configuration or refresh. The protocol does not make these dependencies atomic. As a result, an asset can begin accepting deposits before key dependencies are fully configured; afterward, borrow, withdraw, liquidate, and query paths that depend on valuation can abort because decimals or prices are missing.

## Root Cause
- In [`asset_admin.move:34-58`](../target_repo/sui-move-contract/contracts/protocol/sources/entry_points/admin/asset.move#L34), asset onboarding does not require decimals or oracle dependencies to be ready.
- In [`decimal.move:19-31`](../target_repo/sui-move-contract/contracts/protocol/sources/entry_points/admin/decimal.move#L19), decimals registration is a separate step.
- The main `deposit` path does not depend on decimals or oracle, but the safety checks and valuation paths for `withdraw`, `borrow`, and `liquidate` depend on `CoinDecimalsRegistry` and `XOracle`.

## Internal Pre-conditions
1. The admin has completed asset onboarding, but decimals or oracle dependencies have not yet been filled in.
2. User deposits are already enabled for that asset.

## External Pre-conditions
1. No special external conditions are required; it is enough for the admin to onboard the asset in the wrong order.

## Attack Path
1. The admin onboards the asset and opens it for use.
2. Users successfully deposit.
3. But decimals have not yet been registered, or the oracle is not ready.
4. When users later try to borrow, withdraw, liquidate, or query, the relevant path aborts at the valuation stage.
5. Funds remain stuck until the admin finishes the missing configuration.

## Impact
- This creates a classic fund-lock window without any sophisticated attacker action; incorrect onboarding order alone is sufficient.
- The risk is higher during new-asset launches or emergency migrations.

## Evidence
- Asset onboarding: [`asset_admin.move:34-58`](../target_repo/sui-move-contract/contracts/protocol/sources/entry_points/admin/asset.move#L34)
- Separate decimals registration: [`decimal.move:19-31`](../target_repo/sui-move-contract/contracts/protocol/sources/entry_points/admin/decimal.move#L19)
- Deposit does not depend on registry or oracle: [`market.move:244-299`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/market/market.move#L244)
- Withdraw depends on registry and oracle: [`market.move:301-362`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/market/market.move#L301)
- Borrow depends on registry and oracle: [`market.move:364-431`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/market/market.move#L364)

## PoC
### Single-Finding PoC Materials
- [`pocs/m10/README.md`](../pocs/m10/README.md)
- [`pocs/m10/run.sh`](../pocs/m10/run.sh)
- [`pocs/m10/results/m10_poc.output.txt`](../pocs/m10/results/m10_poc.output.txt)
- [`pocs/m10/sources/m10_poc.move`](../pocs/m10/sources/m10_poc.move)

### Local Validation

```bash
cd pocs/m10
./run.sh
```

Local validation results:
- `m10::m10_poc::deposit_can_happen_before_dependencies_are_ready` passed
- `m10::m10_poc::withdraw_aborts_until_decimals_and_oracle_are_ready` passed
- `m10::m10_poc::withdraw_works_after_dependencies_are_ready` passed

### What the PoC Proves
- After onboarding, the asset can accept deposits first
- While dependencies are incomplete, exit paths fail
- Only after decimals and oracle are both configured can funds exit normally

## Validation Status
Verified.

- Verification method: standalone Move harness + raw terminal output
- Reproduction materials directory: [`pocs/m10`](../pocs/m10)

## Detailed Reproduction Chain
The complete reproduction materials are:

- [`README.md`](../pocs/m10/README.md)
- [`Move.toml`](../pocs/m10/Move.toml)
- [`run.sh`](../pocs/m10/run.sh)
- [`results/m10_poc.output.txt`](../pocs/m10/results/m10_poc.output.txt)
- [`sources/m10_poc.move`](../pocs/m10/sources/m10_poc.move)

The following is excerpted from the corresponding PoC validation report, including the local environment, executed commands, raw output, and conclusion:

### Conclusion

The minimal Move harness confirms that:

- An asset can accept deposits immediately after onboarding
- But if decimals or oracle are still missing, the valuation-dependent withdraw path aborts
- Withdraw becomes executable only after those dependencies are completed

This directly matches the non-atomic onboarding risk in the original protocol.

### Target Code Paths

- [`sui-move-contract/contracts/protocol/sources/entry_points/admin/asset.move#L36`](../target_repo/sui-move-contract/contracts/protocol/sources/entry_points/admin/asset.move#L36)
- [`sui-move-contract/contracts/protocol/sources/entry_points/admin/decimal.move#L19`](../target_repo/sui-move-contract/contracts/protocol/sources/entry_points/admin/decimal.move#L19)
- [`sui-move-contract/contracts/protocol/sources/internal/market/market.move#L244`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/market/market.move#L244)
- [`sui-move-contract/contracts/protocol/sources/internal/market/market.move#L301`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/market/market.move#L301)
- [`sui-move-contract/contracts/protocol/sources/internal/market/market.move#L364`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/market/market.move#L364)

Harness code:
- [`./sources/m10_poc.move`](../pocs/m10/sources/m10_poc.move)

### Local Reproduction

Script executed:
- [`run.sh`](../pocs/m10/run.sh)

Raw output:
- [`results/m10_poc.output.txt`](../pocs/m10/results/m10_poc.output.txt)

Command run:

```bash
cd pocs/m10
sui move test m10_poc --gas-limit 200000000
```

### Actual Output

```text
Running Move unit tests
[ PASS    ] m10::m10_poc::deposit_can_happen_before_dependencies_are_ready
[ PASS    ] m10::m10_poc::withdraw_aborts_until_decimals_and_oracle_are_ready
[ PASS    ] m10::m10_poc::withdraw_works_after_dependencies_are_ready
Test result: OK. Total tests: 3; passed: 3; failed: 0
```

### What the Harness Proves

- After onboarding, the asset can accept deposits immediately
- Before dependencies are complete, funds can enter the pool but exit paths fail
- This is exactly the onboarding-window risk of "deposit first, get stuck later"

## Loss Estimation and Impact Amplification
The risk is not the size of any single deposit, but that once an asset starts accepting deposits, users can become trapped in exit paths afterward. During high-TVL launches or migration windows, even one asset onboarded in the wrong order can expose the entire pool's user funds to a wait-for-admin-repair scenario.

## Mitigation
- Merge asset onboarding, emode support, decimals registration, and oracle feed registration into a single atomic initialization flow.
- Before dependencies are complete, force `deposit_paused = true`.
- Add health-check scripts that forbid opening user entry points for assets whose dependency initialization is incomplete.
