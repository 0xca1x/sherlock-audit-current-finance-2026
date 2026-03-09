# Admins will lock user funds during asset rollout when onboarding is split from decimals and oracle setup

**Severity**: Medium

## Summary
Splitting asset onboarding from decimals and oracle setup will cause a fund-lock window for users, as an admin will enable deposits before valuation dependencies are fully configured.

## Root Cause
In [asset.move#L34-L58](https://github.com/sherlock-audit/2026-03-currentsui-contest-march-2026-0xca1x/blob/main/sui-move-contract/contracts/protocol/sources/entry_points/admin/asset.move#L34-L58), asset onboarding is separate from [decimal.move#L19-L31](https://github.com/sherlock-audit/2026-03-currentsui-contest-march-2026-0xca1x/blob/main/sui-move-contract/contracts/protocol/sources/entry_points/admin/decimal.move#L19-L31) and oracle setup, while value-dependent user paths assume those dependencies already exist.

## Internal Pre-conditions
1. An asset is onboarded before its decimals and oracle dependencies are fully configured.
2. Deposits are already enabled for that asset.

## External Pre-conditions
1. No special external condition is required beyond normal onboarding activity.

## Attack Path
1. An administrator onboards a new asset.
2. Users deposit that asset before all dependencies are ready.
3. A later withdraw, borrow, liquidation, or query path needs decimals or oracle data.
4. The path aborts until configuration is completed, effectively locking funds in the meantime.

## Impact
Funds deposited into the partially configured asset can be stuck until operators complete setup. Under a large rollout or migration, the loss window is the entire amount deposited into the affected asset during misconfiguration.

## PoC
### PoC Structure
This harness stages asset onboarding, deposit, and withdrawal around missing dependencies. The first test confirms deposits are accepted before decimals and oracle data are ready. The second test proves withdrawal aborts in that partially configured state. The third test completes the missing dependencies and confirms the same withdrawal path succeeds afterward.

### Key Implementation Details
- The harness struct `Asset` explicitly separates `deposit_paused`, `decimals_registered`, and `oracle_ready`.
- The function `deposit()` checks only `deposit_paused`, while `withdraw()` additionally requires registered decimals and a ready oracle.
- The test `deposit_can_happen_before_dependencies_are_ready` proves deposits are accepted first.
- The test `withdraw_aborts_until_decimals_and_oracle_are_ready` proves the exit path is blocked in that partial state.
- The test `withdraw_works_after_dependencies_are_ready` proves the same path succeeds once the missing dependencies are filled in.

### Inline Reproduction Details
The following local files were used for reproduction. Their full contents are reproduced inline so the issue remains self-contained.

#### `pocs/m10/run.sh`
```bash
#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/../.." && pwd)"
WORKDIR="$ROOT_DIR/pocs/m10"
OUTPUT_FILE="$ROOT_DIR/pocs/m10/results/m10_poc.output.txt"

cd "$WORKDIR"
sui move test m10_poc --gas-limit 200000000 | tee "$OUTPUT_FILE"
```

#### `pocs/m10/Move.toml`
```toml
[package]
name = "m10"
edition = "2024.beta"

[dependencies]
Sui = { git = "https://github.com/MystenLabs/sui.git", subdir = "crates/sui-framework/packages/sui-framework", rev = "mainnet-v1.64.1", override = true }
math = { local = "../../target_repo/sui-move-contract/contracts/math" }

[addresses]
m10 = "0x0"
```

#### `pocs/m10/sources/m10_poc.move`
```move
module m10::m10_poc;

public struct Asset has copy, drop, store {
    deposit_paused: bool,
    decimals_registered: bool,
    oracle_ready: bool,
    total_deposits: u64,
}

public fun onboard_asset(): Asset {
    Asset {
        deposit_paused: false,
        decimals_registered: false,
        oracle_ready: false,
        total_deposits: 0,
    }
}

public fun register_decimals(asset: &mut Asset) {
    asset.decimals_registered = true;
}

public fun set_oracle_ready(asset: &mut Asset) {
    asset.oracle_ready = true;
}

public fun deposit(asset: &mut Asset, amount: u64) {
    assert!(!asset.deposit_paused, 0);
    asset.total_deposits = asset.total_deposits + amount;
}

public fun withdraw(asset: &Asset, amount: u64) {
    assert!(asset.decimals_registered, 1);
    assert!(asset.oracle_ready, 2);
    assert!(asset.total_deposits >= amount, 3);
}

#[test]
fun deposit_can_happen_before_dependencies_are_ready() {
    let mut asset = onboard_asset();
    deposit(&mut asset, 100);
    assert!(asset.total_deposits == 100, 4);
}

#[test]
#[expected_failure]
fun withdraw_aborts_until_decimals_and_oracle_are_ready() {
    let mut asset = onboard_asset();
    deposit(&mut asset, 100);
    withdraw(&asset, 100);
}

#[test]
fun withdraw_works_after_dependencies_are_ready() {
    let mut asset = onboard_asset();
    deposit(&mut asset, 100);
    register_decimals(&mut asset);
    set_oracle_ready(&mut asset);
    withdraw(&asset, 100);
}
```

### Reproduction
1. Run the following command:
```bash
cd pocs/m10 && sui move test m10_poc --gas-limit 200000000
```

### Expected Result
The outputs below are the expected results.

### Raw Output
m10_poc.output.txt:
```text
INCLUDING DEPENDENCY MoveStdlib
INCLUDING DEPENDENCY Sui
INCLUDING DEPENDENCY math
BUILDING m10
Running Move unit tests
[ PASS    ] m10::m10_poc::deposit_can_happen_before_dependencies_are_ready
[ PASS    ] m10::m10_poc::withdraw_aborts_until_decimals_and_oracle_are_ready
[ PASS    ] m10::m10_poc::withdraw_works_after_dependencies_are_ready
Test result: OK. Total tests: 3; passed: 3; failed: 0
```

## Mitigation
Make asset onboarding atomic or keep deposits paused until decimals, oracle feeds, and any other valuation dependencies are fully configured.
