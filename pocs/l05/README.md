# L05 PoC Validation Report

## Finding

Reserve rounding and reserve-ceil checks can force the final redeemer to leave one unit behind

Related issue file:
- [`findings/L-05-issue-final-redeemer-can-be-forced-to-leave-one-unit-in-reserve.md`](../../findings/L-05-issue-final-redeemer-can-be-forced-to-leave-one-unit-in-reserve.md)

## Conclusion

This harness drives the final-redemption edge case directly and checks that the last redeemer is forced to leave one minimal unit behind. The single passing test is direct evidence of the dust boundary behavior.

Key implementation details:
- The harness function `can_withdraw_after_reserve_check(cash, reserve_ceil, amount)` reproduces the final reserve-boundary comparison.
- The test `final_redeemer_can_be_forced_to_leave_one_unit` proves withdrawing the full remaining cash fails while withdrawing one unit less succeeds.

## Target Code Paths

Reserve boundary math, including `cash_reserve.ceil()`, leaves one minimal unit behind when the pool is nearly fully redeemed.

## Reproduction

1. Run the following command:
```bash
cd pocs/l05 && sui move test l05_poc --gas-limit 200000000
```

## Expected Result

The output below is the expected result of the reproduction.

## Raw Output

l05_poc.output.txt:
```text
INCLUDING DEPENDENCY MoveStdlib
INCLUDING DEPENDENCY Sui
INCLUDING DEPENDENCY math
BUILDING l05
Running Move unit tests
[ PASS    ] l05::l05_poc::final_redeemer_can_be_forced_to_leave_one_unit
Test result: OK. Total tests: 1; passed: 1; failed: 0
```
