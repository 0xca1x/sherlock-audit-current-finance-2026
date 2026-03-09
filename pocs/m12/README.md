# M12 PoC Validation Report

## Finding

ADL-specific close factors can be silently bypassed because ADL liquidation still inherits the market-wide small-debt close-factor exemption

Related issue file:
- [`findings/M-12-issue-adl-close-factor-can-be-bypassed-by-market-threshold.md`](../../findings/M-12-issue-adl-close-factor-can-be-bypassed-by-market-threshold.md)

## Conclusion

This harness compares a larger debt and a smaller debt under ADL. The larger debt obeys the configured ADL close factor, while the smaller debt is fully processed because the market-level bypass threshold overrides the ADL expectation. That is the core mismatch described by the finding.

Key implementation details:
- The harness function `adl_decision(target_debt_value, adl_close_factor, market_close_factor_bypass_min_value)` models the precedence between ADL close factor and market bypass.
- The test `small_debt_bypasses_adl_close_factor` proves a debt below the bypass threshold is fully repayable even though ADL was configured for partial processing.
- The test `larger_debt_obeys_adl_close_factor` acts as the control case for a debt above the threshold.

## Target Code Paths

The ADL path and the market-level close-factor bypass interact such that the bypass threshold is evaluated before the ADL-specific close-factor intent is preserved.

## Reproduction

1. Run the following command:
```bash
cd pocs/m12 && sui move test m12_poc --gas-limit 200000000
```

## Expected Result

The output below is the expected result of the reproduction.

## Raw Output

m12_poc.output.txt:
```text
INCLUDING DEPENDENCY MoveStdlib
INCLUDING DEPENDENCY Sui
INCLUDING DEPENDENCY math
BUILDING m12
Running Move unit tests
[ PASS    ] m12::m12_poc::larger_debt_obeys_adl_close_factor
[ PASS    ] m12::m12_poc::small_debt_bypasses_adl_close_factor
Test result: OK. Total tests: 2; passed: 2; failed: 0
```
