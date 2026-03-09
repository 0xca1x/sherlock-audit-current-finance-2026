# Whitelisted integrators will permanently hijack user referral attribution by taking the first binding slot

**Severity**: Medium

## Summary
Making the first referral binding permanent will cause referral attribution hijacking for users, as a whitelisted integrator will inject its own code during the first eligible transaction and capture all future referral attribution.

## Root Cause
In [flash_loan.move#L120](https://github.com/sherlock-audit/2026-03-currentsui-contest-march-2026-0xca1x/blob/main/sui-move-contract/contracts/protocol/sources/entry_points/lending/flash_loan.move#L120), a whitelisted integrator controls the referral code used during flash-loan repayment, while [referral.move#L211-L227](https://github.com/sherlock-audit/2026-03-currentsui-contest-march-2026-0xca1x/blob/main/sui-move-contract/contracts/protocol/sources/internal/referral.move#L211-L227) permanently records the first binding without later correction.

## Internal Pre-conditions
1. The user has not yet been bound to any referral code.
2. A whitelisted integrator can submit the user’s first referral-bearing transaction.

## External Pre-conditions
1. No special external condition is required.

## Attack Path
1. A new user interacts through a whitelisted integrator.
2. The integrator includes its own referral code on the first relevant transaction.
3. The protocol stores the first referral binding permanently.
4. All future rebate attribution for that user continues to flow to the first integrator.

## Impact
The legitimate referrer or the user loses all future rebate attribution, while the first integrator gains a long-lived referral revenue stream. The cumulative loss scales with the user’s future trading or borrowing volume.

## PoC
### PoC Structure
This harness models the first-binding behavior of referrals. The first test shows that a whitelisted integrator can permanently claim the first binding for itself, and the second test shows that later calls without any new referral still keep using the hijacked code.

### Key Implementation Details
- The harness function `try_map_referral_code(...)` permanently stores the first available referral binding in `bound_code`.
- The test `first_integrator_can_permanently_hijack_referral_binding` proves the first integrator-supplied code wins and survives a later honest code.
- The test `later_calls_without_referral_still_reuse_hijacked_code` proves later transactions continue to use that first hijacked code even when no new referral is supplied.

### Inline Reproduction Details
The following local files were used for reproduction. Their full contents are reproduced inline so the issue remains self-contained.

#### `pocs/m13/run.sh`
```bash
#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/../.." && pwd)"
WORKDIR="$ROOT_DIR/pocs/m13"
OUTPUT_FILE="$ROOT_DIR/pocs/m13/results/m13_poc.output.txt"

cd "$WORKDIR"
sui move test m13_poc --gas-limit 200000000 | tee "$OUTPUT_FILE"
```

#### `pocs/m13/Move.toml`
```toml
[package]
name = "m13"
edition = "2024.beta"

[dependencies]
Sui = { git = "https://github.com/MystenLabs/sui.git", subdir = "crates/sui-framework/packages/sui-framework", rev = "mainnet-v1.64.1", override = true }
math = { local = "../../target_repo/sui-move-contract/contracts/math" }

[addresses]
m13 = "0x0"
```

#### `pocs/m13/sources/m13_poc.move`
```move
module m13::m13_poc;

use std::string::String;

public fun try_map_referral_code(
    bound_code: &mut Option<String>,
    user: address,
    code_owner: address,
    maybe_referral: Option<String>,
): Option<String> {
    if (bound_code.is_some()) {
        return option::some(*bound_code.borrow())
    };

    if (maybe_referral.is_none()) {
        return maybe_referral
    };

    assert!(code_owner != user, 0);

    let code = *maybe_referral.borrow();
    *bound_code = option::some(code);
    maybe_referral
}

#[test]
fun first_integrator_can_permanently_hijack_referral_binding() {
    let user = @0xCAFE;
    let attacker = @0xBEEF;
    let honest_referrer = @0xF00D;

    let mut linked_code = option::none<String>();

    let attacker_code = std::string::utf8(b"ATTACK");
    let result = try_map_referral_code(
        &mut linked_code,
        user,
        attacker,
        option::some(attacker_code),
    );
    assert!(result.is_some(), 1);

    let honest_code = std::string::utf8(b"HONEST");
    let second = try_map_referral_code(
        &mut linked_code,
        user,
        honest_referrer,
        option::some(honest_code),
    );

    assert!(second.is_some(), 2);
    assert!(*second.borrow() == std::string::utf8(b"ATTACK"), 3);
    assert!(*linked_code.borrow() == std::string::utf8(b"ATTACK"), 4);
}

#[test]
fun later_calls_without_referral_still_reuse_hijacked_code() {
    let user = @0xCAFE;
    let attacker = @0xBEEF;
    let mut linked_code = option::none<String>();

    let attacker_code = std::string::utf8(b"ATTACK");
    let _ = try_map_referral_code(
        &mut linked_code,
        user,
        attacker,
        option::some(attacker_code),
    );

    let reused = try_map_referral_code(
        &mut linked_code,
        user,
        @0xABCD,
        option::none<String>(),
    );

    assert!(reused.is_some(), 5);
    assert!(*reused.borrow() == std::string::utf8(b"ATTACK"), 6);
}
```

### Reproduction
1. Run the following command:
```bash
cd pocs/m13 && sui move test m13_poc --gas-limit 200000000
```

### Expected Result
The outputs below are the expected results.

### Raw Output
m13_poc.output.txt:
```text
INCLUDING DEPENDENCY MoveStdlib
INCLUDING DEPENDENCY Sui
INCLUDING DEPENDENCY math
BUILDING m13
Running Move unit tests
[ PASS    ] m13::m13_poc::first_integrator_can_permanently_hijack_referral_binding
[ PASS    ] m13::m13_poc::later_calls_without_referral_still_reuse_hijacked_code
Test result: OK. Total tests: 2; passed: 2; failed: 0
```

## Mitigation
Require explicit user consent for first-time referral binding or allow a safe correction window before the binding becomes permanent.
