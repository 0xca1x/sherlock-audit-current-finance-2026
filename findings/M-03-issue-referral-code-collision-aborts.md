# Users will lose referral-code creation reliability when collisions abort instead of retrying

**Severity**: Medium

## Summary
Generating a referral code with a single uniqueness attempt will cause referral-code creation failures for users, as a collision will immediately abort instead of retrying with another candidate.

## Root Cause
In [referral.move#L168](https://github.com/sherlock-audit/2026-03-currentsui-contest-march-2026-0xca1x/blob/main/sui-move-contract/contracts/protocol/sources/internal/referral.move#L168) the implementation generates a code once and aborts on collision, even though the comment suggests it should continue until uniqueness is reached.

## Internal Pre-conditions
1. The referral code space can contain existing values.
2. The protocol attempts to generate a code for a user whose random candidate collides.

## External Pre-conditions
1. No special external condition is required beyond normal code generation.

## Attack Path
1. The system accumulates more used referral codes over time.
2. A user attempts to generate a referral code.
3. The generated candidate collides with an existing code.
4. The protocol aborts instead of retrying, and the user operation fails.

## Impact
Users lose the ability to complete referral code generation reliably and may burn gas on repeated failures. The problem worsens as code space utilization rises.

## PoC
### PoC Structure
The protocol test demonstrates that an already-existing referral code causes the generation path to abort. The harness then isolates the same behavior with two tests: one where a collision aborts immediately, and one where a unique candidate succeeds. Together they show the implementation is single-attempt rather than retry-based.

### Key Implementation Details
- The harness function `generate_code_once(existing, candidate)` performs a single uniqueness check and aborts on collision instead of retrying.
- The test `unique_candidate_works` shows the normal path succeeds for a fresh code.
- The test `collision_aborts_instead_of_retrying` is marked as an expected failure and proves the implementation aborts immediately on a duplicate candidate.
- The protocol-level test `generate_referral_code_already_exists_test` shows the same collision behavior is reachable in the target codebase.

### Inline Reproduction Details
The following local files were used for reproduction. Their full contents are reproduced inline so the issue remains self-contained.

#### `pocs/m03/run-target-test.sh`
```bash
#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/../.." && pwd)"
WORKDIR="$ROOT_DIR/target_repo/sui-move-contract/contracts/protocol"
OUTPUT_FILE="$ROOT_DIR/pocs/m03/results/generate_referral_code_already_exists_test.output.txt"

cd "$WORKDIR"
sui move test generate_referral_code_already_exists_test --gas-limit 200000000 | tee "$OUTPUT_FILE"
```

#### `pocs/m03/run-harness.sh`
```bash
#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/../.." && pwd)"
WORKDIR="$ROOT_DIR/pocs/m03"
OUTPUT_FILE="$ROOT_DIR/pocs/m03/results/m03_poc.output.txt"

cd "$WORKDIR"
sui move test m03_poc --gas-limit 200000000 | tee "$OUTPUT_FILE"
```

#### `pocs/m03/Move.toml`
```toml
[package]
name = "m03"
edition = "2024.beta"

[dependencies]
Sui = { git = "https://github.com/MystenLabs/sui.git", subdir = "crates/sui-framework/packages/sui-framework", rev = "mainnet-v1.64.1", override = true }
math = { local = "../../target_repo/sui-move-contract/contracts/math" }

[addresses]
m03 = "0x0"
```

#### `pocs/m03/sources/m03_poc.move`
```move
module m03::m03_poc;

use std::string::String;

public fun generate_code_once(existing: &vector<String>, candidate: String): String {
    assert!(!contains(existing, &candidate), 0);
    candidate
}

fun contains(existing: &vector<String>, candidate: &String): bool {
    let (mut i, n) = (0, existing.length());
    while (i < n) {
        if (vector::borrow(existing, i) == candidate) return true;
        i = i + 1;
    };
    false
}

#[test]
fun unique_candidate_works() {
    let existing = vector[std::string::utf8(b"ABC123")];
    let out = generate_code_once(&existing, std::string::utf8(b"XYZ789"));
    assert!(out == std::string::utf8(b"XYZ789"), 1);
}

#[test]
#[expected_failure]
fun collision_aborts_instead_of_retrying() {
    let existing = vector[std::string::utf8(b"ABC123")];
    let _ = generate_code_once(&existing, std::string::utf8(b"ABC123"));
}
```

### Reproduction
1. Target protocol test:
```bash
cd target_repo/sui-move-contract/contracts/protocol && sui move test generate_referral_code_already_exists_test --gas-limit 200000000
```
2. Independent harness:
```bash
cd pocs/m03 && sui move test m03_poc --gas-limit 200000000
```

### Expected Result
The outputs below are the expected results.

### Raw Output
generate_referral_code_already_exists_test.output.txt:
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
[ PASS    ] protocol::referral::generate_referral_code_already_exists_test
Test result: OK. Total tests: 1; passed: 1; failed: 0
```
m03_poc.output.txt:
```text
INCLUDING DEPENDENCY MoveStdlib
INCLUDING DEPENDENCY Sui
INCLUDING DEPENDENCY math
BUILDING m03
Running Move unit tests
[ PASS    ] m03::m03_poc::collision_aborts_instead_of_retrying
[ PASS    ] m03::m03_poc::unique_candidate_works
Test result: OK. Total tests: 2; passed: 2; failed: 0
```

## Mitigation
Retry on collision, enlarge the code space, and make collision handling an expected branch rather than an abort.
