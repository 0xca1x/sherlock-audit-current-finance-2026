# L-01 The reserve uses strict inequalities, permanently stranding the last unit of liquidity

## Severity
Low

## Proposed Title
Callers will strand one unit of liquidity in each reserve when strict boundary checks reject exact-balance usage

## Summary
`borrow_amount()` uses `available_cash > amount`, and `borrow_flash_loan()` uses `amount < cash`. This means users can never borrow an amount that is exactly equal to the available balance, so the last unit of the underlying asset is permanently stranded.

## Root Cause
- In [`reserve.move:181`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/market/reserve.move#L181), regular borrowing requires `self.cash - self.cash_reserve.ceil() > amount`.
- In [`reserve.move:230`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/market/reserve.move#L230), flash loans require `amount < self.cash`.
- Both checks are one unit more conservative than the usual `>=` / `<=` style.

## Internal Pre-conditions
1. The affected reserve still has at least `amount` or `amount + 1` of available cash.
2. The user attempts to borrow or flash-loan an amount exactly equal to the current available balance.

## External Pre-conditions
1. No special external conditions are required; normal user behavior can trigger this.

## Attack Path
1. The user reads the pool's current available balance.
2. The user submits a borrow or flash loan for an amount exactly equal to that available balance.
3. The protocol rejects the operation because of the strict inequality.
4. The same user retries with the amount reduced by one smallest unit, and the transaction succeeds.

## Impact
- The final unit of liquidity cannot be used.
- With high TVL and many pools, this creates systematic stranded dust.

## Evidence
- Strict inequality check: [`reserve.move:181`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/market/reserve.move#L181)
- Flash loan strict inequality check: [`reserve.move:230`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/market/reserve.move#L230)

## PoC
### Single-Finding PoC Materials
- [`pocs/l01/README.md`](../pocs/l01/README.md)
- [`pocs/l01/run.sh`](../pocs/l01/run.sh)
- [`pocs/l01/results/l01_poc.output.txt`](../pocs/l01/results/l01_poc.output.txt)
- [`pocs/l01/sources/l01_poc.move`](../pocs/l01/sources/l01_poc.move)

### Local Validation

Command run:

```bash
cd pocs/l01
./run.sh
```

Local validation results:
- `l01::l01_poc::cannot_borrow_exactly_all_available_cash` passed
- `l01::l01_poc::cannot_flash_loan_exactly_all_cash` passed
- `l01::l01_poc::one_unit_less_still_works` passed

## Validation Status
Verified.

- Verification method: standalone Move harness + raw terminal output
- Reproduction materials directory: [`pocs/l01`](../pocs/l01)

## Detailed Reproduction Chain
The complete reproduction materials are:

- [`README.md`](../pocs/l01/README.md)
- [`Move.toml`](../pocs/l01/Move.toml)
- [`run.sh`](../pocs/l01/run.sh)
- [`results/l01_poc.output.txt`](../pocs/l01/results/l01_poc.output.txt)
- [`sources/l01_poc.move`](../pocs/l01/sources/l01_poc.move)

The following is excerpted from the corresponding PoC validation report, including the local environment, executed commands, raw output, and conclusion:

### Conclusion

The standalone Move harness confirms that:

- A regular borrow cannot take an amount exactly equal to all available cash
- A flash loan also cannot take an amount exactly equal to all available cash
- The operation succeeds only when the amount is reduced by one unit

### Target Code Paths

- [`sui-move-contract/contracts/protocol/sources/internal/market/reserve.move#L181`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/market/reserve.move#L181)
- [`sui-move-contract/contracts/protocol/sources/internal/market/reserve.move#L230`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/market/reserve.move#L230)

Harness code:
- [`./sources/l01_poc.move`](../pocs/l01/sources/l01_poc.move)

### Local Reproduction

Script executed:
- [`run.sh`](../pocs/l01/run.sh)

Raw output:
- [`results/l01_poc.output.txt`](../pocs/l01/results/l01_poc.output.txt)

Command run:

```bash
cd pocs/l01
sui move test l01_poc --gas-limit 200000000
```

### Actual Output

```text
Running Move unit tests
[ PASS    ] l01::l01_poc::cannot_borrow_exactly_all_available_cash
[ PASS    ] l01::l01_poc::cannot_flash_loan_exactly_all_cash
[ PASS    ] l01::l01_poc::one_unit_less_still_works
Test result: OK. Total tests: 3; passed: 3; failed: 0
```

### What the Harness Proves

- Taking the full balance fails
- Taking one unit less succeeds
- Therefore the last unit of liquidity remains stranded over time

## Loss Estimation and Impact Amplification
For a single pool, the loss is only one unit of the underlying asset left idle over the long term, but the issue repeats across every asset pool. For protocols with many assets, this becomes systematic dust accumulation and continually affects the predictability of boundary operations such as "borrow everything" or "flash-loan everything."

## Mitigation
- Unless there is an intentional economic reason to preserve a one-unit safety margin, switch to a safe equivalent implementation based on `>=` / `<=`.
