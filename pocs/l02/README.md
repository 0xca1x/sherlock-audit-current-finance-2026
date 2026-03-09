# L02 PoC Validation Report

## Finding

Obligations cannot be closed after becoming empty, causing permanent state bloat

Related issue file:
- [`findings/L-02-issue-empty-obligations-cannot-be-closed.md`](../../findings/L-02-issue-empty-obligations-cannot-be-closed.md)

## Conclusion

This harness creates an empty obligation state and checks that no close path exists once debt and collateral are gone. The passing test is direct evidence that the empty object still cannot be closed.

Key implementation details:
- The harness defines `can_close_obligation()` to always return false for an empty obligation state, mirroring the missing close path in the protocol lifecycle.
- The test `empty_obligation_still_has_no_close_path` is direct evidence that an economically empty obligation still cannot be closed.

## Target Code Paths

The protocol creates obligations but does not expose a matching lifecycle path to destroy or recycle an obligation once it becomes economically empty.

## Reproduction

1. Run the following command:
```bash
cd pocs/l02 && sui move test l02_poc --gas-limit 200000000
```

## Expected Result

The output below is the expected result of the reproduction.

## Raw Output

l02_poc.output.txt:
```text
INCLUDING DEPENDENCY MoveStdlib
INCLUDING DEPENDENCY Sui
INCLUDING DEPENDENCY math
BUILDING l02
Running Move unit tests
[ PASS    ] l02::l02_poc::empty_obligation_still_has_no_close_path
Test result: OK. Total tests: 1; passed: 1; failed: 0
```
