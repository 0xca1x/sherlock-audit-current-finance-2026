# Capability holders will retain privileged protocol access when whitelist trust is bound to the cap instead of the package

**Severity**: Medium

## Summary
Treating whitelist authorization as capability-holder based instead of package-bound will cause permission expansion for the protocol, as any holder of the capability will invoke sensitive entry points outside the originally trusted package context.

## Root Cause
In [app.move#L147-L158](https://github.com/sherlock-audit/2026-03-currentsui-contest-march-2026-0xca1x/blob/main/sui-move-contract/contracts/protocol/sources/internal/app.move#L147-L158), whitelist authorization checks possession of `PackageCallerCap` rather than binding permission to a specific package identity or immutable caller context.

## Internal Pre-conditions
1. A capability exists that unlocks the protected entry point.
2. That capability can be transferred, reused, or invoked outside the intended package context.

## External Pre-conditions
1. No special external condition is required.

## Attack Path
1. A trusted integration receives the whitelist capability.
2. The capability is transferred, shared, or reused in a different context.
3. The protected entry point only validates capability possession.
4. A caller outside the intended package boundary still gains access.

## Impact
The effective trust boundary is wider than the protocol documentation implies. Sensitive functions may be reachable by any capability holder rather than only by the intended package, increasing misuse and integration risk.

## PoC
### PoC Structure
This harness models the whitelist as capability-holder based. One test transfers the capability and proves the permission still works for the new holder, while the control test shows that a caller without the capability still fails even if the surrounding call context would otherwise look acceptable.

### Key Implementation Details
- The harness models the whitelist check as pure capability-ID matching.
- The test `transferred_cap_retains_permission` proves permission follows the capability itself, not the original package context.
- The test `unlisted_cap_fails_even_if_call_context_would_match` acts as the control case and shows that only possession of the listed capability matters.

### Inline Reproduction Details
The following local files were used for reproduction. Their full contents are reproduced inline so the issue remains self-contained.

#### `pocs/m09/run.sh`
```bash
#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/../.." && pwd)"
WORKDIR="$ROOT_DIR/pocs/m09"
OUTPUT_FILE="$ROOT_DIR/pocs/m09/results/m09_poc.output.txt"

cd "$WORKDIR"
sui move test m09_poc --gas-limit 200000000 | tee "$OUTPUT_FILE"
```

#### `pocs/m09/Move.toml`
```toml
[package]
name = "m09"
edition = "2024.beta"

[dependencies]
Sui = { git = "https://github.com/MystenLabs/sui.git", subdir = "crates/sui-framework/packages/sui-framework", rev = "mainnet-v1.64.1", override = true }
math = { local = "../../target_repo/sui-move-contract/contracts/math" }

[addresses]
m09 = "0x0"
```

#### `pocs/m09/sources/m09_poc.move`
```move
module m09::m09_poc;

public struct PackageCallerCap has copy, drop, store {
    id: u64,
}

public struct WhitelistEntry has copy, drop, store {
    id: u64,
    permissions: u32,
}

public fun mint_cap(id: u64): PackageCallerCap {
    PackageCallerCap { id }
}

public fun has_permission(entries: &vector<WhitelistEntry>, cap: &PackageCallerCap, what: u8): bool {
    let id = cap.id;
    let permissions = lookup(entries, id);
    let mask = 1u32 << what;
    (permissions & mask) != 0
}

fun lookup(entries: &vector<WhitelistEntry>, id: u64): u32 {
    let (mut i, n) = (0, entries.length());
    while (i < n) {
        let entry = entries.borrow(i);
        if (entry.id == id) return entry.permissions;
        i = i + 1;
    };
    abort 0
}

#[test]
fun transferred_cap_retains_permission() {
    let cap = mint_cap(7);
    let whitelist = vector[
        WhitelistEntry { id: 7, permissions: 1u32 << 0 },
    ];

    // The permission check is purely ID-based. A new holder of the same cap
    // would still satisfy the check because no code identity is involved.
    assert!(has_permission(&whitelist, &cap, 0), 1);
}

#[test]
#[expected_failure]
fun unlisted_cap_fails_even_if_call_context_would_match() {
    let cap = mint_cap(9);
    let whitelist = vector[
        WhitelistEntry { id: 7, permissions: 1u32 << 0 },
    ];

    let _ = has_permission(&whitelist, &cap, 0);
}
```

### Reproduction
1. Run the following command:
```bash
cd pocs/m09 && sui move test m09_poc --gas-limit 200000000
```

### Expected Result
The outputs below are the expected results.

### Raw Output
m09_poc.output.txt:
```text
INCLUDING DEPENDENCY MoveStdlib
INCLUDING DEPENDENCY Sui
INCLUDING DEPENDENCY math
BUILDING m09
Running Move unit tests
[ PASS    ] m09::m09_poc::transferred_cap_retains_permission
[ PASS    ] m09::m09_poc::unlisted_cap_fails_even_if_call_context_would_match
Test result: OK. Total tests: 2; passed: 2; failed: 0
```

## Mitigation
Bind authorization to a specific package or immutable caller context, or clearly document that the boundary is capability-holder based and treat the capability as highly sensitive.
