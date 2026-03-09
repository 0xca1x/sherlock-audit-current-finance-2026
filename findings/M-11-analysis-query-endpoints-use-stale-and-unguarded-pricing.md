# M-11 Query endpoints use unguarded pricing and partially stale debt accounting, which can mislead bots and frontends

## Severity
Medium

## Proposed Title
Off-chain integrations will act on non-executable protocol state when query endpoints use stale debt and unguarded prices

## Summary
`market_query` and `obligation_query` are mainly used by frontends and bots, but they do not reuse the same risk-control standard as real execution paths:
- Prices are read through `get_price()` directly, without `EMA/spot tolerance` checks
- `market_query` reads total borrowing directly from `emode_group.borrow_amount()`, and does not roll debt forward to the latest `borrow_index` at query time

As a result, when prices diverge or when there has been no interaction for a long time, query return values can drift away from the state that is actually executable.

## Root Cause
- In [`market_query.move:113-115`](../target_repo/sui-move-contract/contracts/protocol/sources/entry_points/query/market_query.move#L113), query prices use `get_price()` instead of `get_price_with_check()`.
- In [`obligation_query.move:48`](../target_repo/sui-move-contract/contracts/protocol/sources/entry_points/query/obligation_query.move#L48) and [`obligation_query.move:70`](../target_repo/sui-move-contract/contracts/protocol/sources/entry_points/query/obligation_query.move#L70), `get_price()` is also used directly.
- In [`market_query.move:71`](../target_repo/sui-move-contract/contracts/protocol/sources/entry_points/query/market_query.move#L71), `total_debt` comes directly from `emode_group.borrow_amount(asset_type).floor()` and is not recomputed at the current `borrow_index` during the query.

## Internal Pre-conditions
1. Query endpoints still use raw prices or stale debt aggregates.
2. Execution paths simultaneously require checked prices or the latest borrow index.

## External Pre-conditions
1. EMA and spot diverge, or the borrow index keeps changing over time.

## Attack Path
1. A frontend or bot reads price and debt data from query endpoints.
2. Query returns a state inconsistent with the state actually allowed in execution paths.
3. The automation system decides an operation is possible and submits a transaction.
4. The real on-chain execution rejects or behaves differently because of checked prices or the latest debt state.

## Impact
- Liquidation bots or frontends may decide an action is possible based on query results, but real execution reverts because of checked price or updated interest.
- Displayed debt, utilization, and risk can be systematically understated.
- This increases false triggers and failed retries in off-chain automation strategies.

## Evidence
- Query uses unchecked EMA price: [`market_query.move:113-115`](../target_repo/sui-move-contract/contracts/protocol/sources/entry_points/query/market_query.move#L113)
- Obligation query uses unchecked EMA price: [`obligation_query.move:48`](../target_repo/sui-move-contract/contracts/protocol/sources/entry_points/query/obligation_query.move#L48), [`obligation_query.move:70`](../target_repo/sui-move-contract/contracts/protocol/sources/entry_points/query/obligation_query.move#L70)
- Execution paths use checked price: [`market.move:1198`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/market/market.move#L1198), [`market.move:1284`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/market/market.move#L1284)
- Market query total debt is not updated at the current borrow index: [`market_query.move:69-74`](../target_repo/sui-move-contract/contracts/protocol/sources/entry_points/query/market_query.move#L69)

## PoC
### Single-Finding PoC Materials
- [`pocs/m11/README.md`](../pocs/m11/README.md)
- [`pocs/m11/run.sh`](../pocs/m11/run.sh)
- [`pocs/m11/results/m11_poc.output.txt`](../pocs/m11/results/m11_poc.output.txt)
- [`pocs/m11/sources/m11_poc.move`](../pocs/m11/sources/m11_poc.move)

### Local Validation

```bash
cd pocs/m11
./run.sh
```

Local validation results:
- `m11::m11_poc::checked_execution_rejects_same_divergent_price` passed
- `m11::m11_poc::query_path_returns_price_without_guard` passed
- `m11::m11_poc::query_total_debt_can_understate_refreshed_debt` passed

### What the PoC Proves
- Query returns prices without checked-price risk control
- The same price would be rejected in an execution path
- Query debt values can also be lower than the real debt refreshed at the latest borrow index

## Validation Status
Verified.

- Verification method: standalone Move harness + raw terminal output
- Reproduction materials directory: [`pocs/m11`](../pocs/m11)

## Detailed Reproduction Chain
The complete reproduction materials are:

- [`README.md`](../pocs/m11/README.md)
- [`Move.toml`](../pocs/m11/Move.toml)
- [`run.sh`](../pocs/m11/run.sh)
- [`results/m11_poc.output.txt`](../pocs/m11/results/m11_poc.output.txt)
- [`sources/m11_poc.move`](../pocs/m11/sources/m11_poc.move)

The following is excerpted from the corresponding PoC validation report, including the local environment, executed commands, raw output, and conclusion:

### Conclusion

The minimal Move harness confirms that:

- Query endpoints can directly return prices that were not checked against `EMA/spot` tolerance
- The same price set is rejected by the checked execution path
- The debt value read by query can also be lower than the real debt refreshed at the current borrow index

### Target Code Paths

- [`sui-move-contract/contracts/protocol/sources/entry_points/query/market_query.move#L69`](../target_repo/sui-move-contract/contracts/protocol/sources/entry_points/query/market_query.move#L69)
- [`sui-move-contract/contracts/protocol/sources/entry_points/query/market_query.move#L113`](../target_repo/sui-move-contract/contracts/protocol/sources/entry_points/query/market_query.move#L113)
- [`sui-move-contract/contracts/protocol/sources/entry_points/query/obligation_query.move#L48`](../target_repo/sui-move-contract/contracts/protocol/sources/entry_points/query/obligation_query.move#L48)
- [`sui-move-contract/contracts/protocol/sources/internal/market/market.move#L1198`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/market/market.move#L1198)
- [`sui-move-contract/contracts/protocol/sources/internal/market/market.move#L1284`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/market/market.move#L1284)

Harness code:
- [`./sources/m11_poc.move`](../pocs/m11/sources/m11_poc.move)

### Local Reproduction

Script executed:
- [`run.sh`](../pocs/m11/run.sh)

Raw output:
- [`results/m11_poc.output.txt`](../pocs/m11/results/m11_poc.output.txt)

Command run:

```bash
cd pocs/m11
sui move test m11_poc --gas-limit 200000000
```

### Actual Output

```text
Running Move unit tests
[ PASS    ] m11::m11_poc::checked_execution_rejects_same_divergent_price
[ PASS    ] m11::m11_poc::query_path_returns_price_without_guard
[ PASS    ] m11::m11_poc::query_total_debt_can_understate_refreshed_debt
Test result: OK. Total tests: 3; passed: 3; failed: 0
```

### What the Harness Proves

- Query paths return unchecked prices
- Execution paths reject the same prices
- Debt numbers in query can be lower than real debt under the latest interest state

## Loss Estimation and Impact Amplification
The direct losses are usually borne by off-chain automation systems: bots believe a transaction is executable based on query results, but the submission reverts because of checked-price logic or updated interest; or query understates risk, causing delayed liquidation and rebalancing. Losses include failed transaction cost, mistaken liquidation or missed liquidation, and risk systems operating on incorrect state for extended periods.

## Mitigation
- Query endpoints should clearly distinguish:
  - `raw oracle view`
  - `executable protocol view`
- Frontends and bots should default to the same checked-price view used by execution paths.
- For aggregate debt and utilization metrics, query should recompute read-only values at the current `borrow_index`.
