# M07 PoC Validation Report

## Finding

Assets with decimals above 18 can brick liquidation, valuation, referral tracking and query paths because the protocol does not validate decimal bounds

Related issue file:
- [`findings/M-07-issue-decimals-over-18-can-brick-core-paths.md`](../../findings/M-07-issue-decimals-over-18-can-brick-core-paths.md)

## Conclusion

This harness drives the same normalization assumption with different decimals settings. One test shows that values up to 18 decimals still work, while the other shows that decimals above 18 abort the core math path that later protocol flows depend on.

Key implementation details:
- The harness calls the same `pow10`-style decimal normalization assumption used by the protocol math.
- The test `decimals_up_to_18_work` proves the supported upper edge still succeeds.
- The test `decimals_above_18_abort_core_math` proves the protocol assumption breaks immediately at `19` decimals.

## Target Code Paths

The protocol accepts decimals configuration without enforcing an upper bound compatible with its math assumptions, so assets registered above 18 decimals break downstream normalization and valuation logic.

## Reproduction

1. Run the following command:
```bash
cd pocs/m07 && sui move test m07_poc --gas-limit 200000000
```

## Expected Result

The output below is the expected result of the reproduction.

## Raw Output

m07_poc.output.txt:
```text
INCLUDING DEPENDENCY MoveStdlib
INCLUDING DEPENDENCY Sui
INCLUDING DEPENDENCY math
BUILDING m07
Running Move unit tests
[ PASS    ] m07::m07_poc::decimals_above_18_abort_core_math
[ PASS    ] m07::m07_poc::decimals_up_to_18_work
Test result: OK. Total tests: 2; passed: 2; failed: 0
```
