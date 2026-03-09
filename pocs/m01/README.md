# M01 PoC Validation Report

## Finding

Whitelisted integrators will underpay flash loan fees as they can choose the cheapest emode group for the same asset

Related issue file:
- [`findings/M-01-issue-flash-loan-fee-group-selection.md`](../../findings/M-01-issue-flash-loan-fee-group-selection.md)

## Conclusion

This PoC uses the protocol’s own test `test_flash_loan_fee_different_across_groups`. The test configures the same asset across different emode groups and demonstrates that flash loan fees differ by the externally supplied group rather than by an asset-unique internal fee source.
The local shell wrapper simply changes into the protocol package and runs `sui move test test_flash_loan_fee_different_across_groups --gas-limit 200000000`, then saves stdout to `results/test_flash_loan_fee_different_across_groups.output.txt`.

Key implementation details:
- The protocol test `test_flash_loan_fee_different_across_groups` configures the same asset across multiple emode groups and compares the resulting flash-loan fees.
- Its purpose is to prove that fee selection depends on the externally supplied `emode_group` rather than a unique asset-level fee source.

## Target Code Paths

In [`flash_loan.move:126`](../../target_repo/sui-move-contract/contracts/protocol/sources/entry_points/lending/flash_loan.move#L126) the entry accepts `emode_group` directly, and in [`market.move:810`](../../target_repo/sui-move-contract/contracts/protocol/sources/internal/market/market.move#L810) the fee is read from `borrow_emode_group(emode_group)` instead of a unique asset-level fee source.

## Reproduction

1. Run the following command:
```bash
cd target_repo/sui-move-contract/contracts/protocol && sui move test test_flash_loan_fee_different_across_groups --gas-limit 200000000
```

## Expected Result

The output below is the expected result of the reproduction.

## Raw Output

results/test_flash_loan_fee_different_across_groups.output.txt:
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
[ PASS    ] protocol::emode_test::test_flash_loan_fee_different_across_groups
Test result: OK. Total tests: 1; passed: 1; failed: 0
```
