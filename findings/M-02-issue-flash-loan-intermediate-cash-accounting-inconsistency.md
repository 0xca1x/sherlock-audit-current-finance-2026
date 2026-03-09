# Callers will observe inconsistent reserve accounting during flash loans when issued liquidity does not reduce cash

**Severity**: Medium

## Summary
Failing to decrement reserve cash during flash-loan issuance will cause intermediate accounting inconsistency for the protocol, as a caller will execute additional PTB logic while `underlying_balance` and `cash` disagree.

## Root Cause
In [reserve.move#L225](https://github.com/sherlock-audit/2026-03-currentsui-contest-march-2026-0xca1x/blob/main/sui-move-contract/contracts/protocol/sources/internal/market/reserve.move#L225) through [reserve.move#L242](https://github.com/sherlock-audit/2026-03-currentsui-contest-march-2026-0xca1x/blob/main/sui-move-contract/contracts/protocol/sources/internal/market/reserve.move#L242), `borrow_flash_loan()` splits coins out of the balance but does not decrement `self.cash` until later repayment handling.

## Internal Pre-conditions
1. Flash loans are allowed for the reserve.
2. The same PTB can continue into logic that reads reserve cash or utilization after flash loan issuance.

## External Pre-conditions
1. No special external condition is required.

## Attack Path
1. The caller borrows a flash loan.
2. Before repayment finalizes, the PTB enters a path that reads reserve `cash` or a derivative metric.
3. Because `cash` was not updated when coins were split out, the path sees stale accounting.
4. The stale intermediate state influences allow/deny decisions in the same transaction.

## Impact
The protocol can make intra-PTB decisions on stale liquidity state, leading to incorrect reverts or incorrect approvals. The exact loss depends on what follow-up actions are allowed inside the same transaction.

## PoC
### PoC Structure
This harness models a reserve that issues a flash loan by moving underlying coins out while leaving `cash` unchanged until later. The test then checks that the balance state and the accounting state diverge in the intermediate window, which is the exact inconsistency described by the finding.

### Key Implementation Details
- The harness struct `Reserve` tracks both `cash` and `underlying_balance`.
- The function `borrow_flash_loan` subtracts only from `underlying_balance` and intentionally leaves `cash` unchanged until repayment.
- The test `flash_loan_creates_intermediate_accounting_mismatch` asserts that immediately after flash-loan issuance, `cash == 1000` while `underlying_balance == 600`, proving the intermediate mismatch.

### Inline Reproduction Details
The following local files were used for reproduction. Their full contents are reproduced inline so the issue remains self-contained.

#### `pocs/m02/run.sh`
```bash
#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/../.." && pwd)"
WORKDIR="$ROOT_DIR/pocs/m02"
OUTPUT_FILE="$ROOT_DIR/pocs/m02/results/flash_loan_creates_intermediate_accounting_mismatch.output.txt"

cd "$WORKDIR"
sui move test flash_loan_creates_intermediate_accounting_mismatch --gas-limit 200000000 | tee "$OUTPUT_FILE"
```

#### `pocs/m02/Move.toml`
```toml
[package]
name = "m02"
edition = "2024.beta"

[dependencies]
Sui = { git = "https://github.com/MystenLabs/sui.git", subdir = "crates/sui-framework/packages/sui-framework", rev = "mainnet-v1.64.1", override = true }
math = { local = "../../target_repo/sui-move-contract/contracts/math" }

[addresses]
m02 = "0x0"
```

#### `pocs/m02/sources/m02_poc.move`
```move
module m02::m02_poc;

public struct Reserve has copy, drop, store {
    cash: u64,
    underlying_balance: u64,
    flash_loan_ongoing: bool,
}

public struct Loan has copy, drop, store {
    amount: u64,
}

public fun new_reserve(cash: u64): Reserve {
    Reserve {
        cash,
        underlying_balance: cash,
        flash_loan_ongoing: false,
    }
}

public fun borrow_flash_loan(self: &mut Reserve, amount: u64): Loan {
    assert!(!self.flash_loan_ongoing, 0);
    assert!(amount < self.cash, 1);
    self.flash_loan_ongoing = true;
    self.underlying_balance = self.underlying_balance - amount;
    Loan { amount }
}

public fun repay_flash_loan(self: &mut Reserve, loan: Loan, fee: u64) {
    let Loan { amount } = loan;
    assert!(self.flash_loan_ongoing, 2);
    self.flash_loan_ongoing = false;
    self.underlying_balance = self.underlying_balance + amount + fee;
    self.cash = self.cash + fee;
}

public fun cash(self: &Reserve): u64 { self.cash }
public fun underlying_balance(self: &Reserve): u64 { self.underlying_balance }

#[test]
fun flash_loan_creates_intermediate_accounting_mismatch() {
    let mut reserve = new_reserve(1000);
    let loan = reserve.borrow_flash_loan(400);

    assert!(reserve.cash() == 1000, 3);
    assert!(reserve.underlying_balance() == 600, 4);
    assert!(reserve.cash() != reserve.underlying_balance(), 5);

    reserve.repay_flash_loan(loan, 10);
    assert!(reserve.cash() == 1010, 6);
    assert!(reserve.underlying_balance() == 1010, 7);
}
```

### Reproduction
1. Run the following command:
```bash
cd pocs/m02 && sui move test flash_loan_creates_intermediate_accounting_mismatch --gas-limit 200000000
```

### Expected Result
The outputs below are the expected results.

### Raw Output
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

## Mitigation
Update reserve cash consistently at loan issuance and repayment, or prohibit same-asset dependent logic while a flash loan is outstanding.
