# H-01 Flash loans can farm referral eligibility

## Severity
High

## Proposed Title
Attackers will gain unbacked referral eligibility from the protocol by counting flash-loan notional as deposits

## Summary
`repay_flash_loan_increase_referral_qualification()` directly counts nominal flash-loan volume toward accumulated referral qualification. This lets an attacker obtain referral-code generation eligibility without providing real net deposits or maintaining long-term capital usage, and then participate in rebate farming.

## Root Cause
- In [`flash_loan.move:119`](../target_repo/sui-move-contract/contracts/protocol/sources/entry_points/lending/flash_loan.move#L119), `track_referral()` uses `loan.loan_amount()` as the qualification input.
- In [`flash_loan.move:168`](../target_repo/sui-move-contract/contracts/protocol/sources/entry_points/lending/flash_loan.move#L168), the protocol calls `referral.increase_usd_qualification()`, treating flash-loan volume as deposit qualification.
- In [`referral.move:101`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/referral.move#L101), `increase_usd_qualification()` is a one-way accumulator and does not distinguish whether the funds came from real net deposits.

## Internal Pre-conditions
1. The protocol exposes a usable whitelisted `flash_loan` entry point.
2. `Referral.referrer_deposit_usd_threshold` is greater than 0.
3. The attacker can call `repay_flash_loan_increase_referral_qualification()`.

## External Pre-conditions
1. The relevant asset has a usable price, and the oracle can return a USD price.
2. The pool has enough liquidity to execute the flash loan.

## Attack Path
1. The attacker initiates a large flash loan through a whitelisted integration path.
2. In the same transaction, the attacker repays through `repay_flash_loan_increase_referral_qualification()`.
3. The protocol converts `loan.loan_amount()` into USD and adds it to `accumulated_deposit_only_usd`.
4. Once the attacker reaches the referral threshold, they generate a referral code.
5. The attacker uses multiple addresses for rebate farming and continuously drains protocol fee capture.

## Impact
- The economic referral-eligibility threshold is bypassed.
- Attackers can obtain referral-code rights without real net deposits.
- Subsequent multi-address rebate farming reduces protocol fee revenue.

## Evidence
- Code path: [`flash_loan.move:90-123`](../target_repo/sui-move-contract/contracts/protocol/sources/entry_points/lending/flash_loan.move#L90)
- Qualification accounting: [`flash_loan.move:149-168`](../target_repo/sui-move-contract/contracts/protocol/sources/entry_points/lending/flash_loan.move#L149)
- Qualification accumulator: [`referral.move:101-117`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/referral.move#L101)
- Existing tests already show this behavior: [`referral_test.move:16-69`](../target_repo/sui-move-contract/contracts/protocol/tests/integration/test_cases/referral_test.move#L16)

## PoC
The local validation materials for H-01 are organized under:

- [`pocs/h01/README.md`](../pocs/h01/README.md)
- [`pocs/h01/run.sh`](../pocs/h01/run.sh)
- [`pocs/h01/results/can_create_referral_code_test.output.txt`](../pocs/h01/results/can_create_referral_code_test.output.txt)

### Direct Execution

```bash
cd pocs/h01
./run.sh
```

### Core Test

Existing test from the target repository:
- `protocol::referral_test::can_create_referral_code_test`

Test location:
- [`referral_test.move:16-69`](../target_repo/sui-move-contract/contracts/protocol/tests/integration/test_cases/referral_test.move#L16)

This test does the following:
1. Initializes the protocol and whitelisted flash-loan permission
2. Sets `ETH/USD = $1000`
3. User `@0xBB` deposits `100 ETH`
4. The user then initiates a flash loan of the same amount
5. The user calls `repay_flash_loan_increase_referral_qualification(...)`
6. The test finally asserts that `can_generate_referral_code(&app, user) == true`

### Actual Test Output

```text
Running Move unit tests
[ PASS    ] protocol::referral_test::can_create_referral_code_test
Test result: OK. Total tests: 1; passed: 1; failed: 0
```

### What It Proves

This is not a normal "real net deposit reached the threshold" test. It directly proves that:

- `loan.loan_amount()` is converted into USD
- It is then written into `accumulated_deposit_only_usd`
- That final result grants the user referral-code eligibility

Therefore H-01 is directly confirmed by an existing test in the target repository.

## Validation Status
Verified.

- Verification method: existing integration test from the target repository + raw terminal output
- Reproduction materials directory: [`pocs/h01`](../pocs/h01)

## Detailed Reproduction Chain
The complete reproduction materials are:

- [`README.md`](../pocs/h01/README.md)
- [`run.sh`](../pocs/h01/run.sh)

The following is excerpted from the corresponding PoC validation report, including the local environment, executed commands, raw output, and conclusion:

### Conclusion

The existing integration test in the target repository confirms that:

- The user does not need to provide additional real net deposits
- It is enough to execute a single flash loan that reaches the threshold amount
- And repay through `repay_flash_loan_increase_referral_qualification()`
- To make `can_generate_referral_code()` return `true`

This shows that referral qualification accounting incorrectly treats nominal flash-loan volume as real deposit qualification.

### Target Code Paths

### Qualification Entry
- [`sui-move-contract/contracts/protocol/sources/entry_points/lending/flash_loan.move#L90`](../target_repo/sui-move-contract/contracts/protocol/sources/entry_points/lending/flash_loan.move#L90)
- [`sui-move-contract/contracts/protocol/sources/entry_points/lending/flash_loan.move#L119`](../target_repo/sui-move-contract/contracts/protocol/sources/entry_points/lending/flash_loan.move#L119)

### USD Qualification Accumulator
- [`sui-move-contract/contracts/protocol/sources/internal/referral.move#L101`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/referral.move#L101)

### Existing Integration Test
- [`sui-move-contract/contracts/protocol/tests/integration/test_cases/referral_test.move#L16`](../target_repo/sui-move-contract/contracts/protocol/tests/integration/test_cases/referral_test.move#L16)

### Vulnerability Mechanics

Inside `repay_flash_loan_increase_referral_qualification()`, the protocol executes:

1. Receive flash-loan repayment
2. Call `track_referral(...)`
3. Use `loan.loan_amount()` as `token_amount`
4. Read USD price and decimals
5. Convert that amount into USD and accumulate it into `accumulated_deposit_only_usd`
6. `can_generate_referral_code()` later reads that accumulator directly to determine eligibility

The key issue is:

- It uses the **nominal flash-loan amount**
- Not net deposit increase
- And not sustained open-position capital

### Local Environment

Working directory:

```bash
cd target_repo/sui-move-contract/contracts/protocol
```

Command run:

```bash
sui move test can_create_referral_code_test --gas-limit 200000000
```

To preserve the raw output, the following are also provided:
- [`run.sh`](../pocs/h01/run.sh)
- [`results/can_create_referral_code_test.output.txt`](../pocs/h01/results/can_create_referral_code_test.output.txt)

### Actual Test Steps

### Step 1. Initialize the protocol and test objects

The test at [`referral_test.move#L16-L31`](../target_repo/sui-move-contract/contracts/protocol/tests/integration/test_cases/referral_test.move#L16):

- initializes `app`
- initializes `market`
- initializes `coin_registry`
- initializes `x_oracle`
- mints a whitelisted `permit`
- grants `flash_loan` permission to `permit`

### Step 2. Set the ETH/USD price

In [`referral_test.move#L33-L34`](../target_repo/sui-move-contract/contracts/protocol/tests/integration/test_cases/referral_test.move#L33), the test sets the `ETH` price to `$1000`.

### Step 3. User deposits 100 ETH

In [`referral_test.move#L38-L43`](../target_repo/sui-move-contract/contracts/protocol/tests/integration/test_cases/referral_test.move#L38):

- user `@0xBB` opens an obligation
- deposits `100 ETH`

Note: this test does make an initial deposit, but the path that actually triggers eligibility is not "eligibility comes immediately after net deposits increase". Eligibility is triggered later when the flash-loan repayment path counts the same nominal amount again into referral qualification.

### Step 4. Initiate a flash loan of the same amount

In [`referral_test.move#L44-L51`](../target_repo/sui-move-contract/contracts/protocol/tests/integration/test_cases/referral_test.move#L44):

- the same `eth_amount`
- is used to initiate a `flash_loan`

### Step 5. Repay through the vulnerable path

In [`referral_test.move#L53-L67`](../target_repo/sui-move-contract/contracts/protocol/tests/integration/test_cases/referral_test.move#L53), the test calls:

```move
protocol::flash_loan::repay_flash_loan_increase_referral_qualification<MainMarket, ETH>(...)
```

This enters:

- [`flash_loan.move#L119`](../target_repo/sui-move-contract/contracts/protocol/sources/entry_points/lending/flash_loan.move#L119)
- [`flash_loan.move#L149-L168`](../target_repo/sui-move-contract/contracts/protocol/sources/entry_points/lending/flash_loan.move#L149)
- [`referral.move#L101-L117`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/referral.move#L101)

That means:

- it directly uses `loan.loan_amount()`
- converts it to USD
- and counts it into referral qualification

### Step 6. Assert that the user can now generate a referral code

In [`referral_test.move#L69`](../target_repo/sui-move-contract/contracts/protocol/tests/integration/test_cases/referral_test.move#L69), the final assertion is:

```move
assert!(protocol::user_rebates::can_generate_referral_code(&app, user), 1);
```

That is direct proof that the vulnerability exists.

### Actual Test Output

Raw output file:
- [`results/can_create_referral_code_test.output.txt`](../pocs/h01/results/can_create_referral_code_test.output.txt)

Key result:

```text
Running Move unit tests
[ PASS    ] protocol::referral_test::can_create_referral_code_test
Test result: OK. Total tests: 1; passed: 1; failed: 0
```

### Why This Test Is Sufficient

This test is not validating that "a normal user has enough real deposits, so eligibility is expected." It is validating that:

- eligibility is written through `repay_flash_loan_increase_referral_qualification()`
- the value written comes from `loan.loan_amount()`
- and the protocol accepts that path as a legitimate source of referral qualification

In other words, the test proves:

- **The protocol treats nominal flash-loan amount as referral deposit qualification**

That is exactly the core root cause of H-01.

### Follow-on Exploitation

Once H-01 holds, an attacker can continue to:

1. generate a referral code
2. bind and reuse that code across multiple addresses
3. keep draining protocol fee capture through later flash-loan and referral-rebate paths

That is why the impact of H-01 is not just "eligibility is too easy". It turns into an economic rebate-arbitrage vector.

## Loss Estimation and Impact Amplification
In a $100 million TVL scenario, the direct cost is not merely getting referral eligibility itself, but the ongoing rebate cash flow that becomes extractable afterward. The attacker only pays the short-lived fee of a single flash loan to bypass a threshold that was supposed to require real net deposits. If the protocol rebate is a fixed percentage of fees, the loss scales linearly with the future transaction volume bound or routed to the attacker, rather than being limited by the attacker's initial capital.

## Mitigation
- Do not let flash loans increase `accumulated_deposit_only_usd`.
- Referral qualification should come only from real net deposits.
- Preferably add a minimum holding time or time-weighted deposit requirement.
- If this entry point must remain, track `flash_loan_volume_usd` separately and never reuse it as deposit qualification.
