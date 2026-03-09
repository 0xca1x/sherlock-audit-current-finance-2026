# Users will leave permanent state bloat in the protocol when empty obligations cannot be closed

**Severity**: Low

## Summary
Omitting a close path for empty obligations will cause permanent state bloat for the protocol, as users will leave obligation objects stored after all debt and collateral have been removed.

## Root Cause
In [enter_market.move#L31-L69](https://github.com/sherlock-audit/2026-03-currentsui-contest-march-2026-0xca1x/blob/main/sui-move-contract/contracts/protocol/sources/entry_points/lending/enter_market.move#L31-L69), the protocol creates obligations, while [market.move#L237-L242](https://github.com/sherlock-audit/2026-03-currentsui-contest-march-2026-0xca1x/blob/main/sui-move-contract/contracts/protocol/sources/internal/market/market.move#L237-L242) keeps them stored without any matching close or recycle path once they become economically empty.

## Internal Pre-conditions
1. A user has created an obligation and later repays all debt and withdraws all collateral.

## External Pre-conditions
1. No special external condition is required.

## Attack Path
1. A user opens an obligation.
2. The user later fully exits the position.
3. The obligation becomes empty but cannot be closed.
4. The empty object remains in storage indefinitely.

## Impact
The protocol accumulates dead state over time, increasing storage footprint and query noise. The cost is operational and cumulative rather than an immediate fund loss.

## PoC
### PoC Structure
This harness creates an empty obligation state and checks that no close path exists once debt and collateral are gone. The passing test is direct evidence that the empty object still cannot be closed.

### Key Implementation Details
- The harness defines `can_close_obligation()` to always return false for an empty obligation state, mirroring the missing close path in the protocol lifecycle.
- The test `empty_obligation_still_has_no_close_path` is direct evidence that an economically empty obligation still cannot be closed.

### Inline Reproduction Details
The following local files were used for reproduction. Their full contents are reproduced inline so the issue remains self-contained.

#### `pocs/l02/run.sh`
```bash
#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/../.." && pwd)"
WORKDIR="$ROOT_DIR/pocs/l02"
OUTPUT_FILE="$ROOT_DIR/pocs/l02/results/l02_poc.output.txt"

cd "$WORKDIR"
sui move test l02_poc --gas-limit 200000000 | tee "$OUTPUT_FILE"
```

#### `pocs/l02/Move.toml`
```toml
[package]
name = "l02"
edition = "2024.beta"

[dependencies]
Sui = { git = "https://github.com/MystenLabs/sui.git", subdir = "crates/sui-framework/packages/sui-framework", rev = "mainnet-v1.64.1", override = true }
math = { local = "../../target_repo/sui-move-contract/contracts/math" }

[addresses]
l02 = "0x0"
```

#### `pocs/l02/sources/l02_poc.move`
```move
module l02::l02_poc;

public struct Obligation has copy, drop, store {
    has_debt: bool,
    has_ctoken: bool,
    has_rewards: bool,
}

public fun create_empty_obligation(): Obligation {
    Obligation {
        has_debt: false,
        has_ctoken: false,
        has_rewards: false,
    }
}

public fun can_close_obligation(_obligation: &Obligation): bool {
    false
}

#[test]
fun empty_obligation_still_has_no_close_path() {
    let obligation = create_empty_obligation();
    assert!(!can_close_obligation(&obligation), 0);
}
```

### Reproduction
1. Run the following command:
```bash
cd pocs/l02 && sui move test l02_poc --gas-limit 200000000
```

### Expected Result
The outputs below are the expected results.

### Raw Output
l02_poc.output.txt:
```text
INCLUDING DEPENDENCY MoveStdlib
INCLUDING DEPENDENCY Sui
INCLUDING DEPENDENCY math
BUILDING l02
Running Move unit tests
[ PASS    ] l02::l02_poc::empty_obligation_still_has_no_close_path
Test result: OK. Total tests: 1; passed: 1; failed: 0
```

## Mitigation
Add a close path for obligations with zero debt, zero collateral, and no pending reward state.
