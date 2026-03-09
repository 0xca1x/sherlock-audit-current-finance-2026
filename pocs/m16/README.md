# M16 PoC Validation Report

## Finding

The circuit breaker blocks repay paths, preventing borrowers from reducing debt during emergencies

Related issue file:
- [`findings/M-16-issue-circuit-break-blocks-repay-and-traps-borrowers.md`](../../findings/M-16-issue-circuit-break-blocks-repay-and-traps-borrowers.md)

## Conclusion

This harness runs the repay path under two market modes. The first test shows that circuit-break mode blocks the repay path itself, and the second shows the same repay path is allowed when the market is in normal mode.

Key implementation details:
- The harness function `ensure_not_under_circuit_break(is_triggered)` reuses a single gate for both normal and repay paths.
- The test `circuit_break_blocks_repay_path` is an expected failure and proves repay is blocked when the circuit break is active.
- The test `normal_market_allows_repay_path` acts as the control case.

## Target Code Paths

The circuit-break implementation disables repay alongside risk-increasing actions instead of preserving repay as a recovery action.

## Reproduction

1. Run the following command:
```bash
cd pocs/m16 && sui move test m16_poc --gas-limit 200000000
```

## Expected Result

The output below is the expected result of the reproduction.

## Raw Output

m16_poc.output.txt:
```text
INCLUDING DEPENDENCY MoveStdlib
INCLUDING DEPENDENCY Sui
INCLUDING DEPENDENCY math
BUILDING m16
Running Move unit tests
[ PASS    ] m16::m16_poc::circuit_break_blocks_repay_path
[ PASS    ] m16::m16_poc::normal_market_allows_repay_path
Test result: OK. Total tests: 2; passed: 2; failed: 0
```
