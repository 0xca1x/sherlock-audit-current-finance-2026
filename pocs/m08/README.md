# M08 PoC Validation Report

## Finding

Borrowers can lose more collateral than intended because close factor bypass is evaluated per debt asset rather than per obligation

Related issue file:
- [`findings/M-08-issue-close-factor-bypass-applies-per-debt-asset.md`](../../findings/M-08-issue-close-factor-bypass-applies-per-debt-asset.md)

## Conclusion

This harness compares two debt layouts with the same economic total: one unsplit and one split into multiple smaller debt assets. The split layout is tested against the per-asset bypass rule and succeeds in fully bypassing the close factor, while the unsplit debt remains limited by the intended close factor.

Key implementation details:
- The harness function `protocol_decision(...)` applies the close-factor bypass threshold to the target debt asset value rather than to the whole obligation.
- The test `per_asset_bypass_allows_full_liquidation_of_split_debts` splits one debt into two `99`-value legs and proves each leg individually bypasses the close factor.
- The test `unsplit_debt_would_have_been_close_factor_limited` uses a single `198`-value debt and proves that the same economic total would have been limited if it were not split.

## Target Code Paths

The close-factor bypass threshold is evaluated per debt asset instead of per obligation, so the implementation can be satisfied multiple times across a split debt structure.

## Reproduction

1. Run the following command:
```bash
cd pocs/m08 && sui move test m08_poc --gas-limit 200000000
```

## Expected Result

The output below is the expected result of the reproduction.

## Raw Output

m08_poc.output.txt:
```text
INCLUDING DEPENDENCY MoveStdlib
INCLUDING DEPENDENCY Sui
INCLUDING DEPENDENCY math
BUILDING m08
Running Move unit tests
[ PASS    ] m08::m08_poc::per_asset_bypass_allows_full_liquidation_of_split_debts
[ PASS    ] m08::m08_poc::unsplit_debt_would_have_been_close_factor_limited
Test result: OK. Total tests: 2; passed: 2; failed: 0
```
