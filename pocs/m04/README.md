# M04 PoC Validation Report

## Finding

Ended liquidity mining rewards can become uncloseable because residual obligation reward-manager state blocks admin close

Related issue file:
- [`findings/M-04-issue-liquidity-mining-reward-close-can-be-griefed.md`](../../findings/M-04-issue-liquidity-mining-reward-close-can-be-griefed.md)

## Conclusion

The protocol-level test demonstrates that reward-manager cancellation and closure are real, reachable flows. The harness then isolates the griefing edge case by showing that an exited obligation can still keep reward-close state blocked, while a claim-and-close path succeeds when the blocking state is absent.

Key implementation details:
- The harness tracks `PoolReward.num_obligation_reward_managers` and `ObligationRewardManager.has_reward_slot`.
- The test `exited_obligation_still_blocks_reward_close` changes share to zero but still leaves a reward-slot state that prevents `close_pool_reward()` from succeeding.
- The control test `claim_then_close_works` proves the close only succeeds after the reward slot is explicitly cleared.
- The protocol-level tests show the same reward-manager close flow is active in the target repository.

## Target Code Paths

The reward close path in [`reward_manager.move`](../../target_repo/sui-move-contract/contracts/protocol/sources/internal/liquidity/reward_manager.move) and the related liquidity mining entry points allows closure to depend on reward-manager state that can remain non-empty or cancelled-but-not-closable, enabling a griefing window.

## Reproduction

1. Target protocol test:
```bash
cd target_repo/sui-move-contract/contracts/protocol && sui move test test_pool_reward_manager_cancel_and_close --gas-limit 200000000
```
2. Independent harness:
```bash
cd pocs/m04 && sui move test m04_poc --gas-limit 200000000
```

## Expected Result

The output below is the expected result of the reproduction.

## Raw Output

m04_poc.output.txt:
```text
INCLUDING DEPENDENCY MoveStdlib
INCLUDING DEPENDENCY Sui
INCLUDING DEPENDENCY math
BUILDING m04
Running Move unit tests
[ PASS    ] m04::m04_poc::claim_then_close_works
[ PASS    ] m04::m04_poc::exited_obligation_still_blocks_reward_close
Test result: OK. Total tests: 2; passed: 2; failed: 0
```
test_pool_reward_manager_cancel_and_close.output.txt:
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
[ PASS    ] protocol::liquidity_mining_reward_manager::test_pool_reward_manager_cancel_and_close
[ PASS    ] protocol::liquidity_mining_reward_manager::test_pool_reward_manager_cancel_and_close_regression
Test result: OK. Total tests: 2; passed: 2; failed: 0
```
