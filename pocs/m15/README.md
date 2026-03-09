# M15 PoC Validation Report

## Finding

Updating EMode limiter parameters resets current usage, allowing immediate outflow beyond the intended rolling cap

Related issue file:
- [`findings/M-15-issue-updating-emode-limiters-resets-current-usage.md`](../../findings/M-15-issue-updating-emode-limiters-resets-current-usage.md)

## Conclusion

This harness creates limiter usage, replaces the limiter with a configuration update, and checks whether the current usage survives. One test shows that replacing the limiter resets usage even when the limit itself is unchanged, and the control test shows that without the reset the same extra outflow would fail.

Key implementation details:
- The harness struct `Limiter` keeps only `limit` and current `used` amount.
- The function `admin_replace_limiter(limit)` recreates the limiter with `used = 0`.
- The test `replacing_limiter_resets_usage_even_if_limit_is_unchanged` proves an update wipes live usage.
- The test `without_reset_same_extra_outflow_would_fail` proves that without the reset the same extra borrow would exceed the limit.

## Target Code Paths

The limiter update path reconstructs the limiter state instead of preserving in-flight usage, so parameter maintenance also resets the current rolling quota.

## Reproduction

1. Run the following command:
```bash
cd pocs/m15 && sui move test m15_poc --gas-limit 200000000
```

## Expected Result

The output below is the expected result of the reproduction.

## Raw Output

m15_poc.output.txt:
```text
INCLUDING DEPENDENCY MoveStdlib
INCLUDING DEPENDENCY Sui
INCLUDING DEPENDENCY math
BUILDING m15
Running Move unit tests
[ PASS    ] m15::m15_poc::replacing_limiter_resets_usage_even_if_limit_is_unchanged
[ PASS    ] m15::m15_poc::without_reset_same_extra_outflow_would_fail
Test result: OK. Total tests: 2; passed: 2; failed: 0
```
