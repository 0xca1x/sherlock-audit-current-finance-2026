# H01 PoC Validation Report

## Finding

Attackers can qualify for referral eligibility by counting flash-loan volume as deposit qualification

Related issue file:
- [`findings/H-01-issue-flash-loan-referral-qualification-bypass.md`](../../findings/H-01-issue-flash-loan-referral-qualification-bypass.md)

## Conclusion

This PoC uses the protocol’s own integration test. The test initializes the protocol, grants flash-loan permission, sets the ETH/USD price to $1000, deposits `100 ETH` for the user, then executes a flash loan of the same size and repays it through `repay_flash_loan_increase_referral_qualification()`. The final assertion checks that `can_generate_referral_code()` becomes `true` after that path.
The local shell wrapper simply changes into the protocol package and runs `sui move test can_create_referral_code_test --gas-limit 200000000`, then saves stdout to `results/can_create_referral_code_test.output.txt`.

Key implementation details:
- The protocol test initializes the app, market, oracle, and whitelist permission, then sets `ETH/USD = 1000`.
- It deposits `100 ETH`, borrows the same amount through flash loan, and repays through `repay_flash_loan_increase_referral_qualification()`.
- The final assertion is `can_generate_referral_code(&app, user) == true`, so the test directly ties eligibility to the flash-loan repayment path.

## Target Code Paths

In [`flash_loan.move:119`](../../target_repo/sui-move-contract/contracts/protocol/sources/entry_points/lending/flash_loan.move#L119) `track_referral()` uses `loan.loan_amount()` as the qualification input, and in [`referral.move:101`](../../target_repo/sui-move-contract/contracts/protocol/sources/internal/referral.move#L101) `increase_usd_qualification()` only accumulates USD value without distinguishing flash liquidity from net deposits.

## Reproduction

1. Run the following command:
```bash
cd target_repo/sui-move-contract/contracts/protocol && sui move test can_create_referral_code_test --gas-limit 200000000
```

## Expected Result

The output below is the expected result of the reproduction.

## Raw Output

results/can_create_referral_code_test.output.txt:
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
[ PASS    ] protocol::referral_test::can_create_referral_code_test
Test result: OK. Total tests: 1; passed: 1; failed: 0
```
