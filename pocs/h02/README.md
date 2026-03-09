# H02 PoC Validation Report

## Finding

Liquidators will seize excess collateral as liquidation uses unchecked spot prices while the protocol uses guarded prices elsewhere

Related issue file:
- [`findings/H-02-issue-liquidation-uses-unchecked-spot-price.md`](../../findings/H-02-issue-liquidation-uses-unchecked-spot-price.md)

## Conclusion

The PoC has three layers. First, the protocol test `liquidate_ok` shows that the liquidation path is live and executable in the target repository. Second, the independent Move harness recreates only the minimum logic needed for this issue: one function models the guarded price path and rejects large EMA/spot divergence, while another models the liquidation seizure path and computes seizure from spot price. The harness test `checked_price_rejects_large_ema_spot_diff` proves the guarded path rejects the divergence, and `spot_path_seizes_more_than_checked_path` proves the spot-based seizure path takes more collateral under the same repayment inputs. Third, the simulation script plugs in concrete values and quantifies the excess seizure.

Key implementation details:
- The harness defines `checked_price(ema_price_scaled, spot_price_scaled, max_diff_bps)` and aborts when EMA/spot divergence exceeds the allowed bound.
- It separately defines `liquidation_seize_ctokens(...)`, which computes seizure directly from the supplied collateral price without any EMA/spot guard.
- The test `checked_price_rejects_large_ema_spot_diff` proves the guarded path rejects `EMA = 1000` and `spot = 600` under a tight tolerance.
- The test `spot_path_seizes_more_than_checked_path` proves that the exact same repayment inputs produce a larger seizure when the collateral price comes from spot rather than EMA.
- The shell simulation runs `./simulate_seize_delta.sh 100 500 1 1000 600 6 8 1`, which corresponds to a `100` unit repay amount, `5%` liquidation incentive, debt price `$1`, collateral EMA `$1000`, collateral spot `$600`, debt decimals `6`, collateral decimals `8`, and exchange rate `1`.

## Target Code Paths

In [`market.move:1045`](../../target_repo/sui-move-contract/contracts/protocol/sources/internal/market/market.move#L1045) and [`market.move:1046`](../../target_repo/sui-move-contract/contracts/protocol/sources/internal/market/market.move#L1046) liquidation seizure uses `get_spot_price()`, while normal risk checks in [`market.move:1197`](../../target_repo/sui-move-contract/contracts/protocol/sources/internal/market/market.move#L1197) and [`market.move:1283`](../../target_repo/sui-move-contract/contracts/protocol/sources/internal/market/market.move#L1283) use `get_price_with_check()`.

## Reproduction

1. Protocol liquidation path:
```bash
cd target_repo/sui-move-contract/contracts/protocol && sui move test liquidate_ok --gas-limit 200000000
```
2. Independent Move harness:
```bash
cd pocs/h02/harness && sui move test --gas-limit 200000000
```
3. Numerical simulation:
```bash
cd pocs/h02 && ./simulate_seize_delta.sh 100 500 1 1000 600 6 8 1
```

## Expected Result

These results jointly show that the live protocol liquidation path is reachable, the harness reproduces the mismatch between checked pricing and spot-based seizure, and the simulation quantifies the resulting over-seizure.

## Raw Output

harness-test.output.txt:
```text
INCLUDING DEPENDENCY MoveStdlib
INCLUDING DEPENDENCY Sui
INCLUDING DEPENDENCY math
BUILDING h02_harness
Running Move unit tests
[ PASS    ] h02_harness::h02_poc::checked_price_rejects_large_ema_spot_diff
[ PASS    ] h02_harness::h02_poc::spot_path_seizes_more_than_checked_path
Test result: OK. Total tests: 2; passed: 2; failed: 0
```
liquidate_ok.output.txt:
```text
INCLUDING DEPENDENCY MoveStdlib
INCLUDING DEPENDENCY Pyth
INCLUDING DEPENDENCY Sui
INCLUDING DEPENDENCY TestCoin
INCLUDING DEPENDENCY Wormhole
INCLUDING DEPENDENCY math
INCLUDING DEPENDENCY x_oracle
BUILDING protocol
Running Move unit tests
[ PASS    ] protocol::liquidation_test::liquidate_ok
Test result: OK. Total tests: 1; passed: 1; failed: 0
```
simulation.output.txt:
```text
Repay amount                : 100.00000000
Liquidation incentive       : 5.0000%
Debt price                  : $1.00000000
Collateral EMA price        : $1000.00000000
Collateral spot price       : $600.00000000
Exchange rate               : 1.00000000

Seize using EMA collateral  : 0.105000000000 cTokens
Seize using spot collateral : 0.175000000000 cTokens
Extra cTokens seized        : 0.070000000000
Relative increase           : 66.666667%
```
