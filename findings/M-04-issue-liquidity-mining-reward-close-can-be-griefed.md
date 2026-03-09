# Attackers will grief liquidity-mining reward closure for the protocol by leaving blocking reward-manager state behind

**Severity**: Medium

## Summary
Leaving reward-manager closure dependent on state that can remain blocked will cause reward-close griefing for the protocol, as an attacker will keep cleanup from completing after the economic position is otherwise finished.

## Root Cause
In [reward_manager.move#L106-L130](https://github.com/sherlock-audit/2026-03-currentsui-contest-march-2026-0xca1x/blob/main/sui-move-contract/contracts/protocol/sources/internal/liquidity/reward_manager.move#L106-L130), closing a pool reward depends on `num_obligation_reward_managers == 0`, while [reward_manager.move#L196-L208](https://github.com/sherlock-audit/2026-03-currentsui-contest-march-2026-0xca1x/blob/main/sui-move-contract/contracts/protocol/sources/internal/liquidity/reward_manager.move#L196-L208) and [reward_manager.move#L244-L258](https://github.com/sherlock-audit/2026-03-currentsui-contest-march-2026-0xca1x/blob/main/sui-move-contract/contracts/protocol/sources/internal/liquidity/reward_manager.move#L244-L258) allow blocking reward-manager state to remain attached after the economic position is finished.

## Internal Pre-conditions
1. A position participates in liquidity mining rewards.
2. Reward manager state reaches a cancelled or closing condition that still blocks final cleanup.

## External Pre-conditions
1. No special external market condition is required.

## Attack Path
1. A user or integrator enters a reward-bearing position.
2. The reward program is cancelled or moved toward closure.
3. Residual reward-manager state still prevents the close path from completing.
4. The affected position or reward manager remains stuck until manual intervention or additional cleanup.

## Impact
The system and its users incur repeated failed close attempts, extra gas, and lingering reward state. In the worst case, reward-related state remains stuck and operational overhead accumulates.

## PoC
### PoC Structure
The protocol-level test demonstrates that reward-manager cancellation and closure are real, reachable flows. The harness then isolates the griefing edge case by showing that an exited obligation can still keep reward-close state blocked, while a claim-and-close path succeeds when the blocking state is absent.

### Key Implementation Details
- The harness tracks `PoolReward.num_obligation_reward_managers` and `ObligationRewardManager.has_reward_slot`.
- The test `exited_obligation_still_blocks_reward_close` changes share to zero but still leaves a reward-slot state that prevents `close_pool_reward()` from succeeding.
- The control test `claim_then_close_works` proves the close only succeeds after the reward slot is explicitly cleared.
- The protocol-level tests show the same reward-manager close flow is active in the target repository.

### Inline Reproduction Details
The following local files were used for reproduction. Their full contents are reproduced inline so the issue remains self-contained.

#### `pocs/m04/run-target-test.sh`
```bash
#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/../.." && pwd)"
WORKDIR="$ROOT_DIR/target_repo/sui-move-contract/contracts/protocol"
OUTPUT_FILE="$ROOT_DIR/pocs/m04/results/test_pool_reward_manager_cancel_and_close.output.txt"

cd "$WORKDIR"
sui move test test_pool_reward_manager_cancel_and_close --gas-limit 200000000 | tee "$OUTPUT_FILE"
```

#### `pocs/m04/run-harness.sh`
```bash
#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/../.." && pwd)"
WORKDIR="$ROOT_DIR/pocs/m04"
OUTPUT_FILE="$ROOT_DIR/pocs/m04/results/m04_poc.output.txt"

cd "$WORKDIR"
sui move test m04_poc --gas-limit 200000000 | tee "$OUTPUT_FILE"
```

#### `pocs/m04/Move.toml`
```toml
[package]
name = "m04"
edition = "2024.beta"

[dependencies]
Sui = { git = "https://github.com/MystenLabs/sui.git", subdir = "crates/sui-framework/packages/sui-framework", rev = "mainnet-v1.64.1", override = true }
math = { local = "../../target_repo/sui-move-contract/contracts/math" }

[addresses]
m04 = "0x0"
```

#### `pocs/m04/sources/m04_poc.move`
```move
module m04::m04_poc;

public struct PoolReward has copy, drop, store {
    end_time_ms: u64,
    num_obligation_reward_managers: u64,
}

public struct ObligationRewardManager has copy, drop, store {
    share: u64,
    last_update_time_ms: u64,
    has_reward_slot: bool,
}

public fun new_pool_reward(end_time_ms: u64): PoolReward {
    PoolReward {
        end_time_ms,
        num_obligation_reward_managers: 0,
    }
}

public fun new_obligation_reward_manager(
    pool_reward: &mut PoolReward,
    now_ms: u64,
): ObligationRewardManager {
    let mut manager = ObligationRewardManager {
        share: 0,
        last_update_time_ms: now_ms,
        has_reward_slot: false,
    };
    update_obligation_reward_manager(pool_reward, &mut manager, now_ms, true);
    manager
}

public fun change_share(
    pool_reward: &mut PoolReward,
    manager: &mut ObligationRewardManager,
    new_share: u64,
    now_ms: u64,
) {
    update_obligation_reward_manager(pool_reward, manager, now_ms, false);
    manager.share = new_share;
}

public fun claim_after_end(pool_reward: &mut PoolReward, manager: &mut ObligationRewardManager, now_ms: u64) {
    assert!(now_ms >= pool_reward.end_time_ms, 0);
    assert!(manager.has_reward_slot, 1);
    manager.has_reward_slot = false;
    pool_reward.num_obligation_reward_managers = pool_reward.num_obligation_reward_managers - 1;
}

public fun close_pool_reward(pool_reward: PoolReward, now_ms: u64) {
    assert!(now_ms >= pool_reward.end_time_ms, 2);
    assert!(pool_reward.num_obligation_reward_managers == 0, 3);
    let _ = pool_reward;
}

fun update_obligation_reward_manager(
    pool_reward: &mut PoolReward,
    manager: &mut ObligationRewardManager,
    now_ms: u64,
    new_manager: bool,
) {
    if (!new_manager && now_ms == manager.last_update_time_ms) return;

    if (!manager.has_reward_slot && manager.last_update_time_ms <= pool_reward.end_time_ms) {
        manager.has_reward_slot = true;
        pool_reward.num_obligation_reward_managers = pool_reward.num_obligation_reward_managers + 1;
    };

    manager.last_update_time_ms = now_ms;
}

#[test]
#[expected_failure]
fun exited_obligation_still_blocks_reward_close() {
    let mut reward = new_pool_reward(100);
    let mut obligation = new_obligation_reward_manager(&mut reward, 0);

    change_share(&mut reward, &mut obligation, 100, 1);
    change_share(&mut reward, &mut obligation, 0, 50);

    close_pool_reward(reward, 101);
}

#[test]
fun claim_then_close_works() {
    let mut reward = new_pool_reward(100);
    let mut obligation = new_obligation_reward_manager(&mut reward, 0);

    change_share(&mut reward, &mut obligation, 100, 1);
    change_share(&mut reward, &mut obligation, 0, 50);

    claim_after_end(&mut reward, &mut obligation, 101);
    close_pool_reward(reward, 101);
}
```

### Reproduction
1. Target protocol test:
```bash
cd target_repo/sui-move-contract/contracts/protocol && sui move test test_pool_reward_manager_cancel_and_close --gas-limit 200000000
```
2. Independent harness:
```bash
cd pocs/m04 && sui move test m04_poc --gas-limit 200000000
```

### Expected Result
The outputs below are the expected results.

### Raw Output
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

## Mitigation
Allow safe forced cleanup of cancelled reward state, and make closure depend on explicit residual balances rather than on broad manager presence.
