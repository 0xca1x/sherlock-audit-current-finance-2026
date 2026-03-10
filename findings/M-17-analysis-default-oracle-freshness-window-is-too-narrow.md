# M-17 Default oracle freshness is narrower than upstream Pyth freshness, creating avoidable execution freezes

## Severity
Medium

## Proposed Title
Users and liquidators will hit avoidable oracle-stale reverts when the protocol keeps a five-second freshness window over thirty-second Pyth data

## Summary
The oracle subsystem accepts upstream Pyth prices that are up to thirty seconds old, but the protocol consumes those stored prices through a default freshness gate of only five seconds. This creates an unnecessarily narrow execution window where prices remain valid at the adaptor boundary but become stale for the protocol itself.

As a result, if keepers or refreshers do not update prices more frequently than every five seconds, borrow, withdraw, liquidation, and query paths can all revert on stale-price checks even though the upstream source is still considered fresh.

## Root Cause
- In [`x_oracle.move:63`](../target_repo/sui-move-contract/contracts/x_oracle/sources/internal/x_oracle.move#L63), `XOracle` initializes `price_delay_tolerance_ms` to `5000`.
- In [`pyth_adaptor.move:16`](../target_repo/sui-move-contract/contracts/x_oracle/sources/internal/pyth_adaptor.move#L16), the upstream freshness bound is `PRICE_FEED_DELAY_SECONDS = 30`.
- In [`user.move:61-67`](../target_repo/sui-move-contract/contracts/x_oracle/sources/entry_points/user.move#L61), the final execution-side check rejects any price older than `price_delay_tolerance_ms`.
- Test helper initialization at [`oracle_t.move:6-10`](../target_repo/sui-move-contract/contracts/protocol/tests/integration/t/oracle_t.move#L6) does not raise the default tolerance before the oracle is used.

## Internal Pre-conditions
1. The deployment keeps the default `price_delay_tolerance_ms = 5000` or sets another value below the effective keeper refresh cadence.
2. Borrow, withdraw, liquidation, and query paths continue to depend on `get_price()` or `get_price_with_check()` and therefore inherit the same stale-price gate.

## External Pre-conditions
1. Oracle refreshes occur slower than once every five seconds but remain within the upstream thirty-second Pyth freshness window.

## Attack Path
1. A keeper refreshes the oracle price at time `t0`.
2. More than five seconds elapse, but less than thirty seconds elapse.
3. A user or liquidator submits a borrow, withdraw, liquidation, or query-dependent action.
4. The protocol rejects the request on `oracle_stale_price_error()` even though the underlying Pyth data would still pass the adaptor's freshness check.

## Impact
- Borrow, withdraw, liquidation, and query flows can all revert inside a keepers-are-slightly-late but still upstream-fresh window.
- This creates avoidable downtime and raises operational requirements for price refresh cadence.
- Liquidators and users can both miss profitable or protective actions because the protocol-side freshness budget is narrower than the data-source freshness budget.

## Evidence
- Default protocol freshness: [`x_oracle.move:63`](../target_repo/sui-move-contract/contracts/x_oracle/sources/internal/x_oracle.move#L63)
- Upstream Pyth freshness: [`pyth_adaptor.move:16`](../target_repo/sui-move-contract/contracts/x_oracle/sources/internal/pyth_adaptor.move#L16), [`pyth_adaptor.move:84-87`](../target_repo/sui-move-contract/contracts/x_oracle/sources/internal/pyth_adaptor.move#L84)
- Execution-side stale check: [`user.move:61-67`](../target_repo/sui-move-contract/contracts/x_oracle/sources/entry_points/user.move#L61)
- Borrow-side checked pricing: [`market.move:1198`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/market/market.move#L1198), [`market.move:1284`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/market/market.move#L1284)
- Liquidation/query-side price reads: [`market.move:998`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/market/market.move#L998), [`market_query.move:114`](../target_repo/sui-move-contract/contracts/protocol/sources/entry_points/query/market_query.move#L114), [`obligation_query.move:48`](../target_repo/sui-move-contract/contracts/protocol/sources/entry_points/query/obligation_query.move#L48)

## PoC
### Single-Finding PoC Materials
- [`pocs/m17/README.md`](../pocs/m17/README.md)
- [`pocs/m17/run.sh`](../pocs/m17/run.sh)
- [`pocs/m17/results/m17_poc.output.txt`](../pocs/m17/results/m17_poc.output.txt)
- [`pocs/m17/sources/oracle_staleness_poc.move`](../pocs/m17/sources/oracle_staleness_poc.move)

### Local Validation

```bash
cd pocs/m17
./run.sh
```

Local validation results:
- `m17::m17_poc::five_second_old_price_is_still_accepted_by_protocol` passed
- `m17::m17_poc::six_second_old_price_is_valid_for_pyth_but_stale_for_protocol` passed
- `m17::m17_poc::stale_price_blocks_borrow_and_withdraw_paths` passed
- `m17::m17_poc::stale_price_blocks_liquidation_and_query_paths` passed

### What the PoC Proves
- The protocol freshness gate turns stale after five seconds by default.
- The upstream Pyth freshness gate still accepts the same price at six seconds.
- The same stale condition maps into borrow, withdraw, liquidation, and query paths because they all consume protocol-side prices through the same stale check.

## Validation Status
Verified.

- Verification method: code review of initialization and execution paths + standalone Move harness + raw terminal output
- Reproduction materials directory: [`pocs/m17`](../pocs/m17)

## Detailed Reproduction Chain
The complete reproduction materials are:

- [`README.md`](../pocs/m17/README.md)
- [`Move.toml`](../pocs/m17/Move.toml)
- [`run.sh`](../pocs/m17/run.sh)
- [`results/m17_poc.output.txt`](../pocs/m17/results/m17_poc.output.txt)
- [`sources/oracle_staleness_poc.move`](../pocs/m17/sources/oracle_staleness_poc.move)

### Conclusion

The minimal Move harness confirms that the protocol's five-second default freshness rule is materially stricter than the upstream Pyth thirty-second freshness rule. A price that is still source-fresh becomes execution-stale after six seconds, and the same condition blocks borrow, withdraw, liquidation, and query-dependent logic.

### Target Code Paths
- [`sui-move-contract/contracts/x_oracle/sources/internal/x_oracle.move#L63`](../target_repo/sui-move-contract/contracts/x_oracle/sources/internal/x_oracle.move#L63)
- [`sui-move-contract/contracts/x_oracle/sources/internal/pyth_adaptor.move#L16`](../target_repo/sui-move-contract/contracts/x_oracle/sources/internal/pyth_adaptor.move#L16)
- [`sui-move-contract/contracts/x_oracle/sources/entry_points/user.move#L61`](../target_repo/sui-move-contract/contracts/x_oracle/sources/entry_points/user.move#L61)
- [`sui-move-contract/contracts/protocol/sources/internal/market/market.move#L998`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/market/market.move#L998)
- [`sui-move-contract/contracts/protocol/sources/internal/market/market.move#L1198`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/market/market.move#L1198)
- [`sui-move-contract/contracts/protocol/sources/entry_points/query/market_query.move#L114`](../target_repo/sui-move-contract/contracts/protocol/sources/entry_points/query/market_query.move#L114)

### Local Reproduction

Command run:

```bash
cd pocs/m17
sui move test --gas-limit 200000000
```

### Actual Output

```text
Running Move unit tests
[ PASS    ] m17::m17_poc::five_second_old_price_is_still_accepted_by_protocol
[ PASS    ] m17::m17_poc::six_second_old_price_is_valid_for_pyth_but_stale_for_protocol
[ PASS    ] m17::m17_poc::stale_price_blocks_borrow_and_withdraw_paths
[ PASS    ] m17::m17_poc::stale_price_blocks_liquidation_and_query_paths
Test result: OK. Total tests: 4; passed: 4; failed: 0
```

### What the Harness Proves
- The protocol turns stale sooner than the upstream oracle source.
- The mismatch is large enough to create a real execution-freeze window.
- The same stale check is shared by core user, liquidation, and query paths.

## Loss Estimation and Impact Amplification
The immediate loss is availability: users and liquidators see avoidable stale-price reverts while the upstream data is still considered fresh. Under market stress this increases failed transactions, missed liquidations, delayed deleveraging, and operator dependence on unusually aggressive refresh cadence. At scale this can widen bad-debt windows and reduce market usability during the periods when fresh pricing matters most.

## Mitigation
- Raise the default `price_delay_tolerance_ms` so it is not materially narrower than the accepted upstream freshness window.
- Alternatively, enforce the same freshness policy consistently at both the adaptor and protocol-consumption layers.
- If a tighter protocol window is intentional, require initialization to set it explicitly and document the required keeper cadence.
