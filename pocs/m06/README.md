# M06 PoC Validation Report

## Finding

Borrow and withdraw rate limits can remain artificially saturated because refunds only reduce the current segment instead of the segment that recorded the original outflow

Related issue file:
- [`findings/M-06-issue-rate-limiter-refunds-only-current-segment.md`](../../findings/M-06-issue-rate-limiter-refunds-only-current-segment.md)

## Conclusion

This harness builds a segmented limiter model and records borrowing in one segment, then repayment in a later segment. The tests show that the repayment does not release the original segment’s usage and that the stale usage still blocks new borrow capacity after full repay.

Key implementation details:
- The harness stores outflow in rotating limiter segments indexed by time.
- The function `reduce_outflow` only refunds the current segment, not the segment that originally recorded the borrow.
- The test `repay_in_later_segment_does_not_release_prior_borrow_usage` proves usage remains stuck after time advances.
- The test `stuck_usage_blocks_new_borrow_even_after_full_repay` proves the stale usage still blocks a fresh borrow attempt.

## Target Code Paths

The rate limiter logic in [`limiter.move`](../../target_repo/sui-move-contract/contracts/protocol/sources/internal/market/limiter.move) only credits refunds back into the current segment instead of the segments where the original outflow was recorded.

## Reproduction

1. Run the following command:
```bash
cd pocs/m06 && sui move test m06_poc --gas-limit 200000000
```

## Expected Result

The output below is the expected result of the reproduction.

## Raw Output

m06_poc.output.txt:
```text
INCLUDING DEPENDENCY MoveStdlib
INCLUDING DEPENDENCY Sui
INCLUDING DEPENDENCY math
BUILDING m06
Running Move unit tests
[ PASS    ] m06::m06_poc::repay_in_later_segment_does_not_release_prior_borrow_usage
[ PASS    ] m06::m06_poc::stuck_usage_blocks_new_borrow_even_after_full_repay
Test result: OK. Total tests: 2; passed: 2; failed: 0
```
