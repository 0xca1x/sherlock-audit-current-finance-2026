# L01 PoC Validation Report

## Finding

Strict inequality checks leave one unit of reserve liquidity permanently unusable for normal borrows and flash loans

Related issue file:
- [`findings/L-01-issue-strict-inequalities-strand-one-unit-of-liquidity.md`](../../findings/L-01-issue-strict-inequalities-strand-one-unit-of-liquidity.md)

## Conclusion

This harness executes the reserve boundary conditions directly. Two tests show that borrowing or flash-loaning exactly all available cash fails, while the third shows that borrowing one unit less succeeds. That isolates the strict-inequality dust behavior.

Key implementation details:
- The harness reuses the exact strict inequalities: `self.cash - self.cash_reserve > amount` for borrow and `amount < self.cash` for flash loan.
- The tests `cannot_borrow_exactly_all_available_cash` and `cannot_flash_loan_exactly_all_cash` are expected failures and prove the exact-boundary request fails.
- The test `one_unit_less_still_works` proves the same path succeeds one unit below the boundary.

## Target Code Paths

In [`reserve.move:181`](../../target_repo/sui-move-contract/contracts/protocol/sources/internal/market/reserve.move#L181) normal borrow uses a strict `>` comparison, and in [`reserve.move:230`](../../target_repo/sui-move-contract/contracts/protocol/sources/internal/market/reserve.move#L230) flash loan uses a strict `<` comparison.

## Reproduction

1. Run the following command:
```bash
cd pocs/l01 && sui move test l01_poc --gas-limit 200000000
```

## Expected Result

The output below is the expected result of the reproduction.

## Raw Output

l01_poc.output.txt:
```text
INCLUDING DEPENDENCY MoveStdlib
INCLUDING DEPENDENCY Sui
INCLUDING DEPENDENCY math
BUILDING l01
Running Move unit tests
[ PASS    ] l01::l01_poc::cannot_borrow_exactly_all_available_cash
[ PASS    ] l01::l01_poc::cannot_flash_loan_exactly_all_cash
[ PASS    ] l01::l01_poc::one_unit_less_still_works
Test result: OK. Total tests: 3; passed: 3; failed: 0
```
