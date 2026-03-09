# M03 PoC Validation Report

## Finding

Users cannot reliably create referral codes as code collisions abort instead of retrying

Related issue file:
- [`findings/M-03-issue-referral-code-collision-aborts.md`](../../findings/M-03-issue-referral-code-collision-aborts.md)

## Conclusion

The protocol test demonstrates that an already-existing referral code causes the generation path to abort. The harness then isolates the same behavior with two tests: one where a collision aborts immediately, and one where a unique candidate succeeds. Together they show the implementation is single-attempt rather than retry-based.

Key implementation details:
- The harness function `generate_code_once(existing, candidate)` performs a single uniqueness check and aborts on collision instead of retrying.
- The test `unique_candidate_works` shows the normal path succeeds for a fresh code.
- The test `collision_aborts_instead_of_retrying` is marked as an expected failure and proves the implementation aborts immediately on a duplicate candidate.
- The protocol-level test `generate_referral_code_already_exists_test` shows the same collision behavior is reachable in the target codebase.

## Target Code Paths

In [`referral.move:168`](../../target_repo/sui-move-contract/contracts/protocol/sources/internal/referral.move#L168) the implementation generates a code once and aborts on collision, even though the comment suggests it should continue until uniqueness is reached.

## Reproduction

1. Target protocol test:
```bash
cd target_repo/sui-move-contract/contracts/protocol && sui move test generate_referral_code_already_exists_test --gas-limit 200000000
```
2. Independent harness:
```bash
cd pocs/m03 && sui move test m03_poc --gas-limit 200000000
```

## Expected Result

The output below is the expected result of the reproduction.

## Raw Output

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
