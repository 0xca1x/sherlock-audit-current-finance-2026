# Attackers will gain unbacked referral eligibility from the protocol by counting flash-loan notional as deposits

**Severity**: High

## Summary
Counting flash-loan notional as referral deposit qualification will cause unbacked referral eligibility for the protocol, as an attacker will route repayment through `repay_flash_loan_increase_referral_qualification()` and accumulate `loan.loan_amount()` as qualifying deposit volume without supplying matching net deposits.

## Root Cause
In [flash_loan.move#L119](https://github.com/sherlock-audit/2026-03-currentsui-contest-march-2026-0xca1x/blob/main/sui-move-contract/contracts/protocol/sources/entry_points/lending/flash_loan.move#L119) `track_referral()` uses `loan.loan_amount()` as the qualification input, and in [referral.move#L101](https://github.com/sherlock-audit/2026-03-currentsui-contest-march-2026-0xca1x/blob/main/sui-move-contract/contracts/protocol/sources/internal/referral.move#L101) `increase_usd_qualification()` only accumulates USD value without distinguishing flash liquidity from net deposits.

## Internal Pre-conditions
1. Protocol flash loan entry is enabled for at least one whitelisted caller.
2. `Referral.referrer_deposit_usd_threshold` is greater than zero.
3. The caller can reach `repay_flash_loan_increase_referral_qualification()`.

## External Pre-conditions
1. The affected asset has a valid USD oracle price.
2. The reserve has enough liquidity to issue the flash loan.

## Attack Path
1. The attacker uses a whitelisted flash loan integration to borrow a large notional amount.
2. In the same transaction, the attacker repays through `repay_flash_loan_increase_referral_qualification()`.
3. The protocol converts `loan.loan_amount()` into USD and adds it to `accumulated_deposit_only_usd`.
4. The attacker becomes eligible to generate a referral code without supplying matching additional net deposits for that increment of qualification.
5. The attacker later farms rebates across referred volume.

## Impact
The protocol loses fee capture over all subsequent referred volume generated from an eligibility state that should have required real deposited capital rather than transient flash liquidity. The attacker only pays the flash-loan fee and gains a long-lived referral revenue stream.

## PoC
### PoC Structure
The reproduction reuses the protocol integration test `can_create_referral_code_test`. The test initializes the protocol, grants flash-loan permission, sets the ETH/USD price to $1000, deposits `100 ETH` for the user, then executes a flash loan of the same size and repays it through `repay_flash_loan_increase_referral_qualification()`. The final assertion checks that `can_generate_referral_code()` becomes `true` after the flash-loan repayment path adds that same nominal amount into referral qualification.
The wrapper script runs `sui move test can_create_referral_code_test --gas-limit 200000000` in the protocol package and saves stdout to `results/can_create_referral_code_test.output.txt`.

### Key Implementation Details
- The protocol test initializes the app, market, oracle, and whitelist permission, then sets `ETH/USD = 1000`.
- It deposits `100 ETH`, borrows that same amount through flash loan, and repays through `repay_flash_loan_increase_referral_qualification()`.
- The final assertion is `can_generate_referral_code(&app, user) == true`, so the test directly ties referral eligibility to flash-loan volume being counted by the repayment path.

### Inline Reproduction Details
The following local files were used for reproduction. Their full contents are reproduced inline so the issue remains self-contained.

#### `pocs/h01/run.sh`
```bash
#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/../.." && pwd)"
WORKDIR="$ROOT_DIR/target_repo/sui-move-contract/contracts/protocol"
OUTPUT_DIR="$ROOT_DIR/pocs/h01/results"
OUTPUT_FILE="$OUTPUT_DIR/can_create_referral_code_test.output.txt"

mkdir -p "$OUTPUT_DIR"
cd "$WORKDIR"
sui move test can_create_referral_code_test --gas-limit 200000000 | tee "$OUTPUT_FILE"
```

### Reproduction
1. Run the following command:
```bash
cd target_repo/sui-move-contract/contracts/protocol && sui move test can_create_referral_code_test --gas-limit 200000000
```

### Expected Result
The outputs below are the expected results.

### Raw Output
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

## Mitigation
Exclude flash loan volume from referral qualification. Only net deposits, preferably time-weighted deposits, should count toward referral eligibility.
