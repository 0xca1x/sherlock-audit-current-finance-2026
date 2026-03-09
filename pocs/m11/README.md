# M11 PoC Validation Report

## Finding

Off-chain integrations can be misled because query endpoints ignore EMA/spot tolerance checks and expose debt figures that are not refreshed to the current borrow index

Related issue file:
- [`findings/M-11-issue-query-endpoints-use-stale-and-unguarded-pricing.md`](../../findings/M-11-issue-query-endpoints-use-stale-and-unguarded-pricing.md)

## Conclusion

This harness splits the protocol into a checked execution view and a looser query view. One test shows checked execution rejects a divergent price, another shows the query path still returns that unguarded price, and the third shows a query debt total can understate the refreshed debt after borrow-index growth.

Key implementation details:
- The harness separates `checked_price()` from `query_price()` to model the protocol split between execution and query logic.
- The test `checked_execution_rejects_same_divergent_price` proves the checked path rejects a divergent EMA/spot pair.
- The test `query_path_returns_price_without_guard` proves the query path still returns the raw EMA value.
- The test `query_total_debt_can_understate_refreshed_debt` proves a stored debt figure can be lower than the borrow-index-refreshed debt used by execution.

## Target Code Paths

In [`market_query.move:113`](../../target_repo/sui-move-contract/contracts/protocol/sources/entry_points/query/market_query.move#L113) and [`obligation_query.move:48`](../../target_repo/sui-move-contract/contracts/protocol/sources/entry_points/query/obligation_query.move#L48), query endpoints use raw price accessors instead of `get_price_with_check()`, and in [`market_query.move:71`](../../target_repo/sui-move-contract/contracts/protocol/sources/entry_points/query/market_query.move#L71) total debt is not refreshed to the current borrow index.

## Reproduction

1. Run the following command:
```bash
cd pocs/m11 && sui move test m11_poc --gas-limit 200000000
```

## Expected Result

The output below is the expected result of the reproduction.

## Raw Output

m11_poc.output.txt:
```text
INCLUDING DEPENDENCY MoveStdlib
INCLUDING DEPENDENCY Sui
INCLUDING DEPENDENCY math
BUILDING m11
Running Move unit tests
[ PASS    ] m11::m11_poc::checked_execution_rejects_same_divergent_price
[ PASS    ] m11::m11_poc::query_path_returns_price_without_guard
[ PASS    ] m11::m11_poc::query_total_debt_can_understate_refreshed_debt
Test result: OK. Total tests: 3; passed: 3; failed: 0
```
