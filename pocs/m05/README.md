# M05 PoC Validation Report

## Finding

The EMA/spot divergence check is asymmetric because it always divides by spot, allowing upside spot deviations to bypass the configured tolerance

Related issue file:
- [`findings/M-05-issue-ema-spot-tolerance-check-is-asymmetric.md`](../../findings/M-05-issue-ema-spot-tolerance-check-is-asymmetric.md)

## Conclusion

This harness recreates the EMA/spot tolerance comparison logic and feeds it mirrored price deviations. One test shows the downside deviation is rejected more strictly, and the other shows that the upside deviation can pass despite being economically symmetric in magnitude. That demonstrates the asymmetry directly.

Key implementation details:
- The harness implements two formulas: `protocol_diff`, which divides by spot, and `ema_relative_diff`, which divides by EMA.
- The test `upside_spot_deviation_can_slip_past_nominal_tolerance` shows the protocol formula accepts a deviation that the stricter EMA-relative formula would reject.
- The test `downside_spot_deviation_is_stricter` shows the reverse direction becomes stricter under the protocol formula.

## Target Code Paths

The tolerance logic in the protocol’s oracle check path applies the EMA/spot guard asymmetrically, so equivalent upward and downward deviations are not treated the same way.

## Reproduction

1. Run the following command:
```bash
cd pocs/m05 && sui move test m05_poc --gas-limit 200000000
```

## Expected Result

The output below is the expected result of the reproduction.

## Raw Output

m05_poc.output.txt:
```text
INCLUDING DEPENDENCY MoveStdlib
INCLUDING DEPENDENCY Sui
INCLUDING DEPENDENCY math
BUILDING m05
Running Move unit tests
[ PASS    ] m05::m05_poc::downside_spot_deviation_is_stricter
[ PASS    ] m05::m05_poc::upside_spot_deviation_can_slip_past_nominal_tolerance
Test result: OK. Total tests: 2; passed: 2; failed: 0
```
