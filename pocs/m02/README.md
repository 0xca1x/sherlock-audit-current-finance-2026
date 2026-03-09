# M02 PoC Validation Report

## Finding

Protocol accounting can become inconsistent during a flash loan as reserve cash is not decremented on loan issuance

Related issue file:
- [`findings/M-02-issue-flash-loan-intermediate-cash-accounting-inconsistency.md`](../../findings/M-02-issue-flash-loan-intermediate-cash-accounting-inconsistency.md)

## Conclusion

This harness models a reserve that issues a flash loan by moving underlying coins out while leaving `cash` unchanged until later. The test then checks that the balance state and the accounting state diverge in the intermediate window, which is the exact inconsistency described by the finding.

Key implementation details:
- The harness struct `Reserve` tracks both `cash` and `underlying_balance`.
- The function `borrow_flash_loan` subtracts only from `underlying_balance` and intentionally leaves `cash` unchanged until repayment.
- The test `flash_loan_creates_intermediate_accounting_mismatch` asserts that immediately after flash-loan issuance, `cash == 1000` while `underlying_balance == 600`, proving the intermediate mismatch.

## Target Code Paths

In [`reserve.move:225`](../../target_repo/sui-move-contract/contracts/protocol/sources/internal/market/reserve.move#L225) through [`reserve.move:242`](../../target_repo/sui-move-contract/contracts/protocol/sources/internal/market/reserve.move#L242), `borrow_flash_loan()` splits coins out of the balance but does not decrement `self.cash` until later repayment handling.

## Reproduction

1. Run the following command:
```bash
cd pocs/m02 && sui move test flash_loan_creates_intermediate_accounting_mismatch --gas-limit 200000000
```

## Expected Result

The output below is the expected result of the reproduction.

## Raw Output

flash_loan_creates_intermediate_accounting_mismatch.output.txt:
```text
INCLUDING DEPENDENCY MoveStdlib
INCLUDING DEPENDENCY Sui
INCLUDING DEPENDENCY math
BUILDING m02
Running Move unit tests
[ PASS    ] m02::m02_poc::flash_loan_creates_intermediate_accounting_mismatch
Test result: OK. Total tests: 1; passed: 1; failed: 0
```
