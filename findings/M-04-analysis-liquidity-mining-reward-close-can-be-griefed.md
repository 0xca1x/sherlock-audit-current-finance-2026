# M-04 Closing liquidity-mining rewards can be permanently blocked by historical obligations

## Severity
Medium

## Proposed Title
Attackers will grief liquidity-mining reward closure for the protocol by leaving blocking reward-manager state behind

## Summary
After a liquidity-mining reward ends, `close_pool_reward()` requires `num_obligation_reward_managers == 0`. But this counter increases when an obligation first enters the reward pool and does not automatically decrease when the share later becomes zero. It only decreases if the user actively calls `claim_rewards()`. As a result, obligations that participated in the past, later exited, and then lost or abandoned their owner cap can still block reward closure permanently.

## Root Cause
- In [`reward_manager.move:106-130`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/liquidity/reward_manager.move#L106), `close_pool_reward()` strictly requires `num_obligation_reward_managers == 0`.
- In [`reward_manager.move:196-208`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/liquidity/reward_manager.move#L196), a new obligation reward manager immediately enters the update flow after creation.
- In [`reward_manager.move:367-381`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/liquidity/reward_manager.move#L367), as long as that obligation overlaps the reward time window, the reward slot is populated and `num_obligation_reward_managers` is incremented.
- That counter is only decremented in the claim-completion branch at [`reward_manager.move:244-258`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/liquidity/reward_manager.move#L244), not when share becomes zero.

## Internal Pre-conditions
1. The market has a liquidity-mining reward.
2. At least one obligation has participated in that reward pool.

## External Pre-conditions
1. A participant reduces its share to zero before or after reward end and then never claims again.
2. The obligation owner cap goes unused for a long time or is intentionally abandoned.

## Attack Path
1. The attacker creates one or more obligations and enters a rewarded asset pool.
2. The attacker later reduces the position to zero.
3. The attacker never calls `claim_reward` again on those obligations.
4. After the reward ends, the admin tries `close_liquidity_mining_rewards`.
5. Because `num_obligation_reward_managers != 0`, closing fails and the remaining rewards stay locked for the long term.

## Impact
- Ended rewards cannot be closed normally, and the admin cannot recover remaining dust or leftover rewards.
- If this situation accumulates, it consumes reward slots and increases operational complexity.
- An attacker can cheaply mass-produce "historical participants" through low-cost obligations and grief reward management.

## Evidence
- Close depends strictly on the counter reaching zero: [`reward_manager.move:106-130`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/liquidity/reward_manager.move#L106)
- Obligation creation immediately enters tracking: [`reward_manager.move:196-208`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/liquidity/reward_manager.move#L196)
- Counter increments when reward slots are populated: [`reward_manager.move:367-381`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/liquidity/reward_manager.move#L367)
- Counter decrements only when claim completes: [`reward_manager.move:244-258`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/liquidity/reward_manager.move#L244)

## PoC
### Single-Finding PoC Materials
- [`pocs/m04/README.md`](../pocs/m04/README.md)
- [`pocs/m04/run-target-test.sh`](../pocs/m04/run-target-test.sh)
- [`pocs/m04/run-harness.sh`](../pocs/m04/run-harness.sh)
- [`pocs/m04/results/test_pool_reward_manager_cancel_and_close.output.txt`](../pocs/m04/results/test_pool_reward_manager_cancel_and_close.output.txt)
- [`pocs/m04/results/m04_poc.output.txt`](../pocs/m04/results/m04_poc.output.txt)
- [`pocs/m04/sources/m04_poc.move`](../pocs/m04/sources/m04_poc.move)

### The Original Repository Reward-Module Tests Run Locally
Run:

```bash
cd pocs/m04
./run-target-test.sh
```

Local validation results:
- `protocol::liquidity_mining_reward_manager::test_pool_reward_manager_cancel_and_close` passed
- `protocol::liquidity_mining_reward_manager::test_pool_reward_manager_cancel_and_close_regression` passed

This shows that the reward module's main logic is executable in the local environment.

### Standalone Move Harness

Command run:

```bash
cd pocs/m04
./run-harness.sh
```

Local validation results:
- `m04::m04_poc::exited_obligation_still_blocks_reward_close` passed
- `m04::m04_poc::claim_then_close_works` passed

### What the PoC Proves
- Once an obligation has participated in rewards, reward close can still be blocked even after its share later becomes zero.
- Close succeeds only if claim is executed again after the reward ends.
- Therefore, obligations that exited but never claim again form a real blocking condition for close.

## Validation Status
Verified.

- Verification method: existing target-repository tests + standalone Move harness
- Reproduction materials directory: [`pocs/m04`](../pocs/m04)

## Detailed Reproduction Chain
The complete reproduction materials are:

- [`README.md`](../pocs/m04/README.md)
- [`Move.toml`](../pocs/m04/Move.toml)
- [`run-harness.sh`](../pocs/m04/run-harness.sh)
- [`run-target-test.sh`](../pocs/m04/run-target-test.sh)
- [`results/m04_poc.output.txt`](../pocs/m04/results/m04_poc.output.txt)
- [`results/test_pool_reward_manager_cancel_and_close.output.txt`](../pocs/m04/results/test_pool_reward_manager_cancel_and_close.output.txt)
- [`sources/m04_poc.move`](../pocs/m04/sources/m04_poc.move)

The following is excerpted from the corresponding PoC validation report, including the local environment, executed commands, raw output, and conclusion:

### Conclusion

M-04 was validated from two angles:

1. The normal close path in the target repository's reward module is executable
2. A standalone Move harness proves that an obligation that exited but never claimed continues to block close

### Target Code Paths

- [`sui-move-contract/contracts/protocol/sources/internal/liquidity/reward_manager.move#L106`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/liquidity/reward_manager.move#L106)
- [`sui-move-contract/contracts/protocol/sources/internal/liquidity/reward_manager.move#L244`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/liquidity/reward_manager.move#L244)
- [`sui-move-contract/contracts/protocol/sources/internal/liquidity/reward_manager.move#L367`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/liquidity/reward_manager.move#L367)

Target repository tests:
- [`sui-move-contract/contracts/protocol/sources/internal/liquidity/reward_manager.move#L726`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/liquidity/reward_manager.move#L726)
- [`sui-move-contract/contracts/protocol/sources/internal/liquidity/reward_manager.move#L900`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/liquidity/reward_manager.move#L900)

Harness code:
- [`./sources/m04_poc.move`](../pocs/m04/sources/m04_poc.move)

### Local Reproduction

Scripts executed:
- [`run-target-test.sh`](../pocs/m04/run-target-test.sh)
- [`run-harness.sh`](../pocs/m04/run-harness.sh)

Raw output:
- [`results/test_pool_reward_manager_cancel_and_close.output.txt`](../pocs/m04/results/test_pool_reward_manager_cancel_and_close.output.txt)
- [`results/m04_poc.output.txt`](../pocs/m04/results/m04_poc.output.txt)

### 1. Target Repository Test

```bash
cd target_repo/sui-move-contract/contracts/protocol
sui move test test_pool_reward_manager_cancel_and_close --gas-limit 200000000
```

Key output:

```text
Running Move unit tests
[ PASS    ] protocol::liquidity_mining_reward_manager::test_pool_reward_manager_cancel_and_close
[ PASS    ] protocol::liquidity_mining_reward_manager::test_pool_reward_manager_cancel_and_close_regression
Test result: OK. Total tests: 2; passed: 2; failed: 0
```

### 2. Harness Test

```bash
cd pocs/m04
sui move test m04_poc --gas-limit 200000000
```

Key output:

```text
Running Move unit tests
[ PASS    ] m04::m04_poc::claim_then_close_works
[ PASS    ] m04::m04_poc::exited_obligation_still_blocks_reward_close
Test result: OK. Total tests: 2; passed: 2; failed: 0
```

### What These Two Parts Prove Together

- The original repository logic can close rewards on the normal path where all participants eventually claim
- But if an obligation participated in a reward and later never claims again, `num_obligation_reward_managers == 0` can never be satisfied
- Therefore the admin close operation can be blocked indefinitely by historical obligations

## Loss Estimation and Impact Amplification
The loss mainly materializes as reward states that cannot be closed as intended, failed cleanup of positions, and repeated retries of follow-up admin transactions. If reward closure is maliciously blocked, the protocol or users bear extra gas cost, manual operational intervention, and state-bloat cost. In extreme cases, some reward balances can remain stuck in an uncloseable state for a long time.

## Mitigation
- When obligation share becomes zero and the reward has ended, allow the reward slot to be cleaned up automatically.
- Add an admin sweep or force-close mechanism that only recovers records with unclaimable or zero claimable balances.
- Do not make `close_pool_reward` depend strictly on every historical obligation having to claim.
