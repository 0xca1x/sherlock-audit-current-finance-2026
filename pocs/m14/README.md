# M14 PoC Validation Report

## Finding

Liquidation eligibility is evaluated with unchecked EMA prices while normal borrow/withdraw safety checks require EMA/spot tolerance validation

Related issue file:
- [`findings/M-14-issue-liquidation-eligibility-uses-weaker-oracle-checks-than-normal-risk-paths.md`](../../findings/M-14-issue-liquidation-eligibility-uses-weaker-oracle-checks-than-normal-risk-paths.md)

## Conclusion

This harness separates the checked path from the liquidation-eligibility path. One test proves the checked path rejects a large EMA/spot divergence, and the other shows that the liquidation path can still mark the position unsafe under a weaker oracle view even when the spot-based execution view has already recovered.

Key implementation details:
- The harness keeps two separate views: `price_with_check()` for guarded execution and `liquidation_collateral_value_uses_unchecked_ema()` for the weaker liquidation eligibility view.
- The test `checked_path_rejects_large_ema_spot_divergence` proves the guarded path rejects a large divergence.
- The test `liquidation_path_can_flag_position_unsafe_even_when_spot_view_has_recovered` proves the liquidation-side view can still mark the position unsafe under weaker assumptions.

## Target Code Paths

Liquidation eligibility uses a weaker oracle check than the checked-price logic used by borrow and withdraw risk paths, so the protocol splits its oracle safety policy across execution modes.

## Reproduction

1. Run the following command:
```bash
cd pocs/m14 && sui move test m14_poc --gas-limit 200000000
```

## Expected Result

The output below is the expected result of the reproduction.

## Raw Output

m14_poc.output.txt:
```text
INCLUDING DEPENDENCY MoveStdlib
INCLUDING DEPENDENCY Sui
INCLUDING DEPENDENCY math
BUILDING m14
Running Move unit tests
[ PASS    ] m14::m14_poc::checked_path_rejects_large_ema_spot_divergence
[ PASS    ] m14::m14_poc::liquidation_path_can_flag_position_unsafe_even_when_spot_view_has_recovered
Test result: OK. Total tests: 2; passed: 2; failed: 0
```
