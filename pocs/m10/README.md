# M10 PoC Validation Report

## Finding

Assets can accept deposits before decimals and oracle dependencies are fully configured, creating a fund-lock window

Related issue file:
- [`findings/M-10-issue-asset-onboarding-is-non-atomic-and-can-lock-funds.md`](../../findings/M-10-issue-asset-onboarding-is-non-atomic-and-can-lock-funds.md)

## Conclusion

This harness stages asset onboarding, deposit, and withdrawal around missing dependencies. The first test confirms deposits are accepted before decimals and oracle data are ready. The second test proves withdrawal aborts in that partially configured state. The third test completes the missing dependencies and confirms the same withdrawal path succeeds afterward.

Key implementation details:
- The harness struct `Asset` explicitly separates `deposit_paused`, `decimals_registered`, and `oracle_ready`.
- The function `deposit()` checks only `deposit_paused`, while `withdraw()` additionally requires registered decimals and a ready oracle.
- The test `deposit_can_happen_before_dependencies_are_ready` proves deposits are accepted first.
- The test `withdraw_aborts_until_decimals_and_oracle_are_ready` proves the exit path is blocked in that partial state.
- The test `withdraw_works_after_dependencies_are_ready` proves the same path succeeds once the missing dependencies are filled in.

## Target Code Paths

In [`asset.move`](../../target_repo/sui-move-contract/contracts/protocol/sources/entry_points/admin/asset.move) onboarding is separate from decimals registration in [`decimal.move`](../../target_repo/sui-move-contract/contracts/protocol/sources/entry_points/admin/decimal.move), while value-dependent user paths rely on those dependencies being present.

## Reproduction

1. Run the following command:
```bash
cd pocs/m10 && sui move test m10_poc --gas-limit 200000000
```

## Expected Result

The output below is the expected result of the reproduction.

## Raw Output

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
