# M-02 Reserve book `cash` diverges from the real balance during a flash loan

## Severity
Medium

## Proposed Title
Callers will observe inconsistent reserve accounting during flash loans when issued liquidity does not reduce cash

## Summary
When a flash loan is issued, the protocol only splits assets out of the underlying balance but does not reduce `reserve.cash` at the same time. This creates an intermediate accounting mismatch during the flash loan within the same PTB, which can affect later logic that depends on `cash`.

## Root Cause
- In [`reserve.move:225-231`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/market/reserve.move#L225), `borrow_flash_loan()` only calls `flash_loan_withdraw()`.
- In [`reserve.move:242-246`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/market/reserve.move#L242), repayment only joins the underlying balance back.
- `self.cash` is not updated during the intermediate period.

## Internal Pre-conditions
1. Flash loans are enabled for the asset.
2. The same transaction executes other logic after the flash loan that depends on reserve state.

## External Pre-conditions
1. The pool has enough underlying balance to issue the flash loan.

## Attack Path
1. The attacker initiates a flash loan.
2. The protocol splits assets out of the real underlying balance, but `cash` remains unchanged.
3. Within the same transaction, other logic depending on `cash`, `util_rate`, or liquidity checks is executed.
4. That logic still reads the stale book state.

## Impact
- Intermediate liquidity checks can become distorted.
- In complex integrations this can cause unexpected passes or unexpected rejections.
- It increases hidden regression risk for future feature changes.

## Evidence
- Borrow path: [`reserve.move:225-231`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/market/reserve.move#L225)
- Repayment path: [`reserve.move:234-254`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/market/reserve.move#L234)

## PoC
### Single-Finding PoC Materials
- [`pocs/m02/README.md`](../pocs/m02/README.md)
- [`pocs/m02/run.sh`](../pocs/m02/run.sh)
- [`pocs/m02/results/flash_loan_creates_intermediate_accounting_mismatch.output.txt`](../pocs/m02/results/flash_loan_creates_intermediate_accounting_mismatch.output.txt)
- [`pocs/m02/sources/m02_poc.move`](../pocs/m02/sources/m02_poc.move)

### Local Validation

Command run:

```bash
cd pocs/m02
./run.sh
```

Local validation results:
- `m02::m02_poc::flash_loan_creates_intermediate_accounting_mismatch` passed

### What the PoC Proves
This test reproduces the key behavior of the target protocol:
- Issuing a flash loan only reduces `underlying_balance`
- `cash` stays unchanged during the loan
- Therefore an intermediate accounting mismatch appears
- After repayment plus fee accounting, the state becomes aligned again

Key assertions in the test:
- After the loan, `cash == 1000`
- After the loan, `underlying_balance == 600`
- And `cash != underlying_balance`

This directly matches the accounting mismatch risk in the target repository.

## Validation Status
Verified.

- Verification method: standalone Move harness + raw terminal output
- Reproduction materials directory: [`pocs/m02`](../pocs/m02)

## Detailed Reproduction Chain
The complete reproduction materials are:

- [`README.md`](../pocs/m02/README.md)
- [`Move.toml`](../pocs/m02/Move.toml)
- [`run.sh`](../pocs/m02/run.sh)
- [`results/flash_loan_creates_intermediate_accounting_mismatch.output.txt`](../pocs/m02/results/flash_loan_creates_intermediate_accounting_mismatch.output.txt)
- [`sources/m02_poc.move`](../pocs/m02/sources/m02_poc.move)

The following is excerpted from the corresponding PoC validation report, including the local environment, executed commands, raw output, and conclusion:

### Conclusion

The standalone Move harness confirms that:

- Issuing a flash loan only reduces `underlying_balance`
- `cash` remains unchanged during the loan
- Before repayment completes, `cash` and the real underlying balance diverge in the intermediate state

This directly matches the accounting issue in the target protocol's `reserve.borrow_flash_loan()` / `repay_flash_loan()`.

### Target Code Paths

- [`sui-move-contract/contracts/protocol/sources/internal/market/reserve.move#L225`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/market/reserve.move#L225)
- [`sui-move-contract/contracts/protocol/sources/internal/market/reserve.move#L242`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/market/reserve.move#L242)

Harness code:
- [`./sources/m02_poc.move`](../pocs/m02/sources/m02_poc.move)

### Local Reproduction

Script executed:
- [`run.sh`](../pocs/m02/run.sh)

Raw output:
- [`results/flash_loan_creates_intermediate_accounting_mismatch.output.txt`](../pocs/m02/results/flash_loan_creates_intermediate_accounting_mismatch.output.txt)

Command run:

```bash
cd pocs/m02
sui move test flash_loan_creates_intermediate_accounting_mismatch --gas-limit 200000000
```

### Actual Output

```text
Running Move unit tests
[ PASS    ] m02::m02_poc::flash_loan_creates_intermediate_accounting_mismatch
Test result: OK. Total tests: 1; passed: 1; failed: 0
```

### What the Harness Proves

The key assertions in the test are:

- After the loan, `cash == 1000`
- After the loan, `underlying_balance == 600`
- And `cash != underlying_balance`

After repayment plus fee accounting:

- `cash == 1010`
- `underlying_balance == 1010`

This shows that protocol accounting becomes temporarily distorted during the middle stage of the flash loan lifecycle.

## Loss Estimation and Impact Amplification
This issue is more about state mismatch and execution ambiguity. It does not necessarily let an attacker steal assets directly, but it pollutes later logic in the same PTB that depends on available cash, utilization, and safety boundaries. That can let paths succeed when they should be rejected, or cause valid paths to fail. The upper bound of the impact depends on what follow-on operations the protocol allows in the same transaction.

## Mitigation
- Reduce `cash` when issuing the flash loan and restore it on repayment.
- Or prohibit other critical state changes for that asset while the flash loan is in progress.
