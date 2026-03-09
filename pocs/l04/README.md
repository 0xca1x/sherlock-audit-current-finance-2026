# L04 PoC Validation Report

## Finding

`obligation_query` floors current debt, so integrations that use it for `repay all` can leave residual debt

Related issue file:
- [`findings/L-04-issue-obligation-query-floors-debt-and-understates-repay-all.md`](../../findings/L-04-issue-obligation-query-floors-debt-and-understates-repay-all.md)

## Conclusion

This harness compares an exact-integer debt case against a debt case with a remainder. The first test shows there is no issue when the debt is already exact, and the second shows the query floor understates what a repay-all call would need once a remainder exists.

Key implementation details:
- The harness compares `query_debt_amount(current_debt).floor()` against `amount_needed_to_fully_clear(current_debt).ceil()`.
- The test `query_floor_can_understate_repay_all_amount` proves the repay-all target is larger than the displayed query amount when the debt contains a remainder.
- The test `exact_integer_debt_has_no_gap` is the control case.

## Target Code Paths

The query path rounds debt down instead of exposing a ceil or exact repay-all amount, so off-chain callers can underestimate what must actually be repaid.

## Reproduction

1. Run the following command:
```bash
cd pocs/l04 && sui move test l04_poc --gas-limit 200000000
```

## Expected Result

The output below is the expected result of the reproduction.

## Raw Output

l04_poc.output.txt:
```text
INCLUDING DEPENDENCY MoveStdlib
INCLUDING DEPENDENCY Sui
INCLUDING DEPENDENCY math
BUILDING l04
Running Move unit tests
[ PASS    ] l04::l04_poc::exact_integer_debt_has_no_gap
[ PASS    ] l04::l04_poc::query_floor_can_understate_repay_all_amount
Test result: OK. Total tests: 2; passed: 2; failed: 0
```
