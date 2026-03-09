# L-04 `obligation_query` floors debt, so `repay all` integrations can underpay by one unit

## Severity
Low

## Proposed Title
Integrations will under-repay user debt when obligation queries round repay-all amounts down

## Summary
When `obligation_query` returns a user's current debt, it directly applies `floor()` to the debt computed from the latest `borrow_index`. But the protocol internally uses `ceil()` semantics to determine whether the debt has actually been fully repaid.

As a result, if a frontend or bot directly uses the query's returned `amount` as the "repay everything" amount, it can underpay by one unit whenever fractional debt exists, leaving residual debt behind.

## Root Cause
- In [`obligation_query.move:62-70`](../target_repo/sui-move-contract/contracts/protocol/sources/entry_points/query/obligation_query.move#L62), the query returns `debt.debt(market_borrow_index).floor()`.
- In [`obligation.move:177`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/market/obligation.move#L177), the internal repayment-clearing check uses `unsafe_debt_amount().ceil()`.
- This creates a mismatch between the displayed debt amount and the amount actually required to clear the debt.

## Internal Pre-conditions
1. After interest accrual, the user's debt contains a fractional component or sub-unit remainder.
2. The integrator treats the query return value as the repay-all target.

## External Pre-conditions
1. No special external conditions are required; this occurs whenever interest accrues.

## Attack Path
1. The user's debt develops a rounding gap after the borrow index advances.
2. A frontend or bot reads the floored debt value from the query.
3. The integrator attempts `repay all` with that amount.
4. The actual on-chain debt is still slightly higher than the queried value, leaving a small unpaid residue.

## Impact
- Transactions built from the query result for `repay all` can underpay by one unit.
- Residual debt can continue to exist and may block a full exit, full collateral withdrawal, or position closure.
- This is the kind of rounding drift most likely to affect off-chain integrations and UIs.

## Evidence
- Query floors debt: [`obligation_query.move:62-70`](../target_repo/sui-move-contract/contracts/protocol/sources/entry_points/query/obligation_query.move#L62)
- Internal debt clearing uses `ceil`: [`obligation.move:177-184`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/market/obligation.move#L177)

## PoC
### Single-Finding PoC Materials
- [`pocs/l04/README.md`](../pocs/l04/README.md)
- [`pocs/l04/run.sh`](../pocs/l04/run.sh)
- [`pocs/l04/results/l04_poc.output.txt`](../pocs/l04/results/l04_poc.output.txt)
- [`pocs/l04/sources/l04_poc.move`](../pocs/l04/sources/l04_poc.move)

### Local Validation

```bash
cd pocs/l04
./run.sh
```

Local validation results:
- `l04::l04_poc::query_floor_can_understate_repay_all_amount` passed
- `l04::l04_poc::exact_integer_debt_has_no_gap` passed

## Validation Status
Verified.

- Verification method: standalone Move harness + raw terminal output
- Reproduction materials directory: [`pocs/l04`](../pocs/l04)

## Detailed Reproduction Chain
The complete reproduction materials are:

- [`README.md`](../pocs/l04/README.md)
- [`Move.toml`](../pocs/l04/Move.toml)
- [`run.sh`](../pocs/l04/run.sh)
- [`results/l04_poc.output.txt`](../pocs/l04/results/l04_poc.output.txt)
- [`sources/l04_poc.move`](../pocs/l04/sources/l04_poc.move)

The following is excerpted from the corresponding PoC validation report, including the local environment, executed commands, raw output, and conclusion:

### Conclusion

The standalone Move harness confirms that:

- The debt value returned by the query after `floor` can be smaller than the `ceil` amount actually required to clear the debt
- When debt contains a fractional component, using the queried amount for `repay all` underpays by one unit
- Integer debt does not have this mismatch

### Target Code Paths

- [`sui-move-contract/contracts/protocol/sources/entry_points/query/obligation_query.move#L62`](../target_repo/sui-move-contract/contracts/protocol/sources/entry_points/query/obligation_query.move#L62)
- [`sui-move-contract/contracts/protocol/sources/internal/market/obligation.move#L177`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/market/obligation.move#L177)

Harness code:
- [`./sources/l04_poc.move`](../pocs/l04/sources/l04_poc.move)

### Local Reproduction

Script executed:
- [`run.sh`](../pocs/l04/run.sh)

Raw output:
- [`results/l04_poc.output.txt`](../pocs/l04/results/l04_poc.output.txt)

Command run:

```bash
cd pocs/l04
sui move test l04_poc --gas-limit 200000000
```

### Actual Output

```text
Running Move unit tests
[ PASS    ] l04::l04_poc::exact_integer_debt_has_no_gap
[ PASS    ] l04::l04_poc::query_floor_can_understate_repay_all_amount
Test result: OK. Total tests: 2; passed: 2; failed: 0
```

### What the Harness Proves

- `floor` and `ceil` diverge when debt has a fractional component
- The query display value cannot be used directly as the exact debt-clearing amount

## Loss Estimation and Impact Amplification
Once the query floors debt, the most direct consequence is that integrators who use the returned value as the repay-all target will consistently underpay a small amount of debt. The single-transaction difference is usually only one smallest unit, but it can still cause transaction failures, residual dust debt, or mismatches between the UI display and on-chain settlement.

## Mitigation
- The query layer should additionally return:
  - `repay_all_amount`
  - or directly return the debt-clearing amount after `ceil`
- If the current field is kept, the API documentation should clearly state that it is only a display value, not the precise amount needed to clear the debt.
