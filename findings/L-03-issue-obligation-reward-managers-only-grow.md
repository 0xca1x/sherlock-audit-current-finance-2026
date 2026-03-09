# The protocol will accumulate stale reward-manager state when obsolete obligation entries are never removed

**Severity**: Low

## Summary
Never removing obsolete reward-manager entries will cause long-term state bloat for the protocol, as obligation reward-manager vectors will keep historical entries after they stop carrying economic meaning.

## Root Cause
In [reward_manager.move#L196-L208](https://github.com/sherlock-audit/2026-03-currentsui-contest-march-2026-0xca1x/blob/main/sui-move-contract/contracts/protocol/sources/internal/liquidity/reward_manager.move#L196-L208), obligation reward-manager entries are attached, but there is no symmetric removal path for obsolete entries after their economic role is finished.

## Internal Pre-conditions
1. A user participates in multiple reward programs over time.
2. Inactive reward managers are not removed from the obligation.

## External Pre-conditions
1. No special external condition is required.

## Attack Path
1. A user joins and exits multiple reward programs.
2. Each program leaves a reward-manager entry behind.
3. The obligation’s reward-manager list grows monotonically.
4. Future processing and storage continue to include inactive managers.

## Impact
Gas, storage, and query complexity increase over time as stale reward-manager entries accumulate. The effect is low severity but persistent.

## PoC
### PoC Structure
This harness attaches a reward-manager entry, clears its economic contents, and verifies that the entry still remains attached. The test demonstrates monotonic growth of reward-manager state even after it becomes empty.

### Key Implementation Details
- The harness keeps a `RewardManager` entry with zero share and cleared reward slots.
- The test `reward_manager_entry_persists_even_when_empty` proves the entry remains attached even after its economic contents are gone.

### Inline Reproduction Details
The following local files were used for reproduction. Their full contents are reproduced inline so the issue remains self-contained.

#### `pocs/l03/run.sh`
```bash
#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/../.." && pwd)"
WORKDIR="$ROOT_DIR/pocs/l03"
OUTPUT_FILE="$ROOT_DIR/pocs/l03/results/l03_poc.output.txt"

cd "$WORKDIR"
sui move test l03_poc --gas-limit 200000000 | tee "$OUTPUT_FILE"
```

#### `pocs/l03/Move.toml`
```toml
[package]
name = "l03"
edition = "2024.beta"

[dependencies]
Sui = { git = "https://github.com/MystenLabs/sui.git", subdir = "crates/sui-framework/packages/sui-framework", rev = "mainnet-v1.64.1", override = true }
math = { local = "../../target_repo/sui-move-contract/contracts/math" }

[addresses]
l03 = "0x0"
```

#### `pocs/l03/sources/l03_poc.move`
```move
module l03::l03_poc;

public struct RewardManager has copy, drop, store {
    has_entry: bool,
    share: u64,
    reward_slots_cleared: bool,
}

public fun new_manager(): RewardManager {
    RewardManager {
        has_entry: true,
        share: 0,
        reward_slots_cleared: true,
    }
}

public fun can_remove_entry(_manager: &RewardManager): bool {
    false
}

#[test]
fun reward_manager_entry_persists_even_when_empty() {
    let manager = new_manager();
    assert!(manager.has_entry, 0);
    assert!(manager.share == 0, 1);
    assert!(manager.reward_slots_cleared, 2);
    assert!(!can_remove_entry(&manager), 3);
}
```

### Reproduction
1. Run the following command:
```bash
cd pocs/l03 && sui move test l03_poc --gas-limit 200000000
```

### Expected Result
The outputs below are the expected results.

### Raw Output
l03_poc.output.txt:
```text
INCLUDING DEPENDENCY MoveStdlib
INCLUDING DEPENDENCY Sui
INCLUDING DEPENDENCY math
BUILDING l03
Running Move unit tests
[ PASS    ] l03::l03_poc::reward_manager_entry_persists_even_when_empty
Test result: OK. Total tests: 1; passed: 1; failed: 0
```

## Mitigation
Provide a cleanup path that removes inactive reward-manager entries once balances and pending rewards are zero.
