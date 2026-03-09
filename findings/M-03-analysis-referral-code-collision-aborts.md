# M-03 Referral code generation aborts immediately on collision

## Severity
Medium

## Proposed Title
Users will lose referral-code creation reliability when collisions abort instead of retrying

## Summary
The comment on referral-code generation claims it will keep generating until it finds a unique value, but the actual implementation only generates one candidate. If that candidate collides, the function aborts immediately. As the code space becomes more occupied, users will face random failures when creating referral codes.

## Root Cause
- In [`referral.move:168-170`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/referral.move#L168), the code generates a random string only once and then directly executes `assert!(!contains(...))`.
- The implementation is inconsistent with the comment that says "keep generating until we find one that doesn't exist".

## Internal Pre-conditions
1. The system already contains some number of referral codes.
2. A new user requests a referral code.

## External Pre-conditions
1. The randomness source returns a code that already exists.

## Attack Path
1. A user calls `generate_referral_code()`.
2. The random generator produces a colliding code.
3. The contract aborts directly instead of retrying.

## Impact
- Users cannot create referral codes reliably.
- As system usage grows, this moves from a low-probability edge case to a visible production failure.

## Evidence
- Generation logic: [`referral.move:155-170`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/referral.move#L155)

## PoC
### Single-Finding PoC Materials
- [`pocs/m03/README.md`](../pocs/m03/README.md)
- [`pocs/m03/run-target-test.sh`](../pocs/m03/run-target-test.sh)
- [`pocs/m03/run-harness.sh`](../pocs/m03/run-harness.sh)
- [`pocs/m03/results/generate_referral_code_already_exists_test.output.txt`](../pocs/m03/results/generate_referral_code_already_exists_test.output.txt)
- [`pocs/m03/results/m03_poc.output.txt`](../pocs/m03/results/m03_poc.output.txt)
- [`pocs/m03/sources/m03_poc.move`](../pocs/m03/sources/m03_poc.move)

### Local Validation

Target repository test:

```bash
cd pocs/m03
./run-target-test.sh
```

Local validation results:
- `protocol::referral::generate_referral_code_already_exists_test` passed

Harness test:

```bash
cd pocs/m03
./run-harness.sh
```

Local validation results:
- `m03::m03_poc::unique_candidate_works` passed
- `m03::m03_poc::collision_aborts_instead_of_retrying` passed

### What the PoC Proves
This harness reproduces the real behavior of the current implementation with minimal logic:
- If the candidate code does not collide, it succeeds
- If the candidate code collides, it aborts immediately
- There is no retry logic at all

This matches the issue in the target repository where the comment says the code will keep generating until uniqueness is found, but the implementation actually tries only once.

## Validation Status
Verified.

- Verification method: existing target-repository test + standalone Move harness
- Reproduction materials directory: [`pocs/m03`](../pocs/m03)

## Detailed Reproduction Chain
The complete reproduction materials are:

- [`README.md`](../pocs/m03/README.md)
- [`Move.toml`](../pocs/m03/Move.toml)
- [`run-harness.sh`](../pocs/m03/run-harness.sh)
- [`run-target-test.sh`](../pocs/m03/run-target-test.sh)
- [`results/generate_referral_code_already_exists_test.output.txt`](../pocs/m03/results/generate_referral_code_already_exists_test.output.txt)
- [`results/m03_poc.output.txt`](../pocs/m03/results/m03_poc.output.txt)
- [`sources/m03_poc.move`](../pocs/m03/sources/m03_poc.move)

The following is excerpted from the corresponding PoC validation report, including the local environment, executed commands, raw output, and conclusion:

### Conclusion

M-03 was validated from two angles:

1. An existing test in the target repository confirms that duplicate codes fail
2. A standalone Move harness confirms that the current implementation only tries once and has no retry logic

### Target Code Paths

- [`sui-move-contract/contracts/protocol/sources/internal/referral.move#L155`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/referral.move#L155)
- [`sui-move-contract/contracts/protocol/sources/internal/referral.move#L168`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/referral.move#L168)

Target repository test:
- [`sui-move-contract/contracts/protocol/sources/internal/referral.move#L544`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/referral.move#L544)

Harness code:
- [`./sources/m03_poc.move`](../pocs/m03/sources/m03_poc.move)

### Local Reproduction

Scripts executed:
- [`run-target-test.sh`](../pocs/m03/run-target-test.sh)
- [`run-harness.sh`](../pocs/m03/run-harness.sh)

Raw output:
- [`results/generate_referral_code_already_exists_test.output.txt`](../pocs/m03/results/generate_referral_code_already_exists_test.output.txt)
- [`results/m03_poc.output.txt`](../pocs/m03/results/m03_poc.output.txt)

### 1. Target Repository Test

```bash
cd target_repo/sui-move-contract/contracts/protocol
sui move test generate_referral_code_already_exists_test --gas-limit 200000000
```

Key output:

```text
Running Move unit tests
[ PASS    ] protocol::referral::generate_referral_code_already_exists_test
Test result: OK. Total tests: 1; passed: 1; failed: 0
```

### 2. Harness Test

```bash
cd pocs/m03
sui move test m03_poc --gas-limit 200000000
```

Key output:

```text
Running Move unit tests
[ PASS    ] m03::m03_poc::collision_aborts_instead_of_retrying
[ PASS    ] m03::m03_poc::unique_candidate_works
Test result: OK. Total tests: 2; passed: 2; failed: 0
```

### What These Two Parts Prove Together

- The target repository really does fail when a duplicate code is hit
- The reason is not "bad luck in randomness", but that the implementation itself only attempts one candidate
- Once a collision occurs, the protocol aborts directly instead of generating the next candidate

## Loss Estimation and Impact Amplification
The direct loss materializes as failures to create referral codes for real users, repeated transaction rollbacks, and interrupted growth campaigns rather than immediate fund loss. As code-space occupancy rises, the collision probability also rises, making more real users pay gas and opportunity cost.

## Mitigation
- Implement bounded retries.
- Increase the code space.
- Return a clear error code for collisions to improve monitoring and troubleshooting.
