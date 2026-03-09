# L-03 Liquidity-mining `ObligationRewardManager` records only grow and are never removed

## Severity
Low

## Proposed Title
The protocol will accumulate stale reward-manager state when obsolete obligation entries are never removed

## Summary
`PoolRewardManager.obligation_reward_managers` creates a record for every obligation that has ever participated in rewards, but no corresponding deletion path exists in scope. Even after an obligation's share drops to zero and all rewards are fully claimed, the record remains in the table permanently.

## Root Cause
- In [`reward_manager.move:196-208`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/liquidity/reward_manager.move#L196), new obligation records are `add`ed into `obligation_reward_managers`.
- In scope, only `add`, `borrow_mut`, and `contains` are used; no `remove` was found.
- `claim_rewards()` only clears individual reward slots and does not remove the whole `ObligationRewardManager` record.

## Internal Pre-conditions
1. A user's obligation participates in multiple reward programs or reward managers over time.
2. Expired or settled reward managers are not removed.

## External Pre-conditions
1. No special external conditions are required; normal long-term usage is enough.

## Attack Path
1. A user repeatedly joins different reward programs.
2. The number of reward managers attached to the obligation continues to grow.
3. Later, even after some reward programs have expired, the related manager records remain.
4. The obligation's storage footprint and future processing cost continue to increase.

## Impact
- The more obligations participate in liquidity mining, the larger the reward-manager table becomes.
- Over time this increases shared-object storage size and management complexity.
- Combined with `L-02`, where empty obligations cannot be closed, the state bloat becomes more visible.

## Evidence
- Table definition: [`reward_manager.move:19-24`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/liquidity/reward_manager.move#L19)
- Record insertion: [`reward_manager.move:196-208`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/liquidity/reward_manager.move#L196)
- No path was found in scope that deletes this table entry

## PoC
### Single-Finding PoC Materials
- [`pocs/l03/README.md`](../pocs/l03/README.md)
- [`pocs/l03/run.sh`](../pocs/l03/run.sh)
- [`pocs/l03/results/l03_poc.output.txt`](../pocs/l03/results/l03_poc.output.txt)
- [`pocs/l03/sources/l03_poc.move`](../pocs/l03/sources/l03_poc.move)

### Local Validation

```bash
cd pocs/l03
./run.sh
```

Local validation results:
- `l03::l03_poc::reward_manager_entry_persists_even_when_empty` passed

### What the PoC Proves
- Reward-manager table entries remain even when empty
- No deletion path was found in scope
- Therefore the table only grows with historical obligations

## Validation Status
Verified.

- Verification method: standalone Move harness + raw terminal output
- Reproduction materials directory: [`pocs/l03`](../pocs/l03)

## Detailed Reproduction Chain
The complete reproduction materials are:

- [`README.md`](../pocs/l03/README.md)
- [`Move.toml`](../pocs/l03/Move.toml)
- [`run.sh`](../pocs/l03/run.sh)
- [`results/l03_poc.output.txt`](../pocs/l03/results/l03_poc.output.txt)
- [`sources/l03_poc.move`](../pocs/l03/sources/l03_poc.move)

The following is excerpted from the corresponding PoC validation report, including the local environment, executed commands, raw output, and conclusion:

### Conclusion

The code paths and minimal Move harness confirm that:

- A reward manager persists a table entry for each obligation that has ever participated in rewards
- No path exists in scope to delete the full manager record
- Even when the share is zero and reward slots are empty, the record still remains

### Target Code Paths

- [`sui-move-contract/contracts/protocol/sources/internal/liquidity/reward_manager.move#L19`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/liquidity/reward_manager.move#L19)
- [`sui-move-contract/contracts/protocol/sources/internal/liquidity/reward_manager.move#L196`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/liquidity/reward_manager.move#L196)

Harness code:
- [`./sources/l03_poc.move`](../pocs/l03/sources/l03_poc.move)

### Local Reproduction

Script executed:
- [`run.sh`](../pocs/l03/run.sh)

Raw output:
- [`results/l03_poc.output.txt`](../pocs/l03/results/l03_poc.output.txt)

Command run:

```bash
cd pocs/l03
sui move test l03_poc --gas-limit 200000000
```

### Actual Output

```text
Running Move unit tests
[ PASS    ] l03::l03_poc::reward_manager_entry_persists_even_when_empty
Test result: OK. Total tests: 1; passed: 1; failed: 0
```

### What the Harness Proves

- Manager records still exist in the empty state
- The model has no deletion entry point
- This matches the target protocol's issue where table entries only grow and never shrink

## Loss Estimation and Impact Amplification
Reward-manager records that only grow and never shrink permanently leave invalid state on obligations. The short-term impact is increased query and maintenance complexity; the long-term impact is higher gas and storage costs, especially when users repeatedly move across multiple reward programs.

## Mitigation
- Delete the corresponding `ObligationRewardManager` when `share == 0` and all `rewards` are empty.
- Or introduce explicit reward-manager garbage collection on the market side.
