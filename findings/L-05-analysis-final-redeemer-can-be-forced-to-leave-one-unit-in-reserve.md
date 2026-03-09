# L-05 Reserve rounding can force the final redeemer to leave one unit of cash behind

## Severity
Low

## Proposed Title
Final redeemers will leave one unit of dust in reserve when the last withdrawal hits the reserve ceiling

## Summary
`burn_ctokens()` uses integer multiplication on the exchange rate when computing redeemable underlying, and `withdraw_underlying()` separately requires `cash - amount >= cash_reserve.ceil()`. When `cash_reserve` contains a tiny positive fraction but its `ceil()` is `1`, the final redeemer can be forced to leave one unit of cash in the reserve even though they should theoretically be able to withdraw all underlying.

This boundary behavior is explicitly acknowledged in the built-in tests inside `reserve.move`.

## Root Cause
- In [`reserve.move:190`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/market/reserve.move#L190), `burn_ctokens()` first computes an integer `redeem_collateral_amount`.
- In [`reserve.move:312-314`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/market/reserve.move#L312), `withdraw_underlying()` then requires the remaining `cash >= cash_reserve.ceil()`.
- When `cash_reserve` is a tiny positive number, `ceil()` rounds it up to `1`, which prevents the last full redemption from succeeding.

## Internal Pre-conditions
1. The pool is already close to being fully redeemed, with only a tiny balance left.
2. Reserve cash and `cash_reserve.ceil()` both affect the final redeemable amount calculation.

## External Pre-conditions
1. No special external conditions are required; this can happen whenever the pool is nearly empty.

## Attack Path
1. The final redeemer attempts to redeem the full remaining balance.
2. The protocol preserves the last smallest unit in its boundary calculation.
3. The transaction can only succeed partially or after reducing the amount by one unit.
4. One dust unit remains in the pool permanently.

## Impact
- The final redeemer receives one unit less of the underlying asset.
- One unit of cash dust remains in the pool over the long term.
- In assets with very small denominations or scripted "redeem all" flows, this can reappear repeatedly.

## Evidence
- Redemption path: [`reserve.move:184-191`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/market/reserve.move#L184)
- Reserve-ceil check: [`reserve.move:306-315`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/market/reserve.move#L306)
- The official tests already acknowledge this behavior: [`reserve.move:602`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/market/reserve.move#L602)

## PoC
### Single-Finding PoC Materials
- [`pocs/l05/README.md`](../pocs/l05/README.md)
- [`pocs/l05/run.sh`](../pocs/l05/run.sh)
- [`pocs/l05/results/l05_poc.output.txt`](../pocs/l05/results/l05_poc.output.txt)
- [`pocs/l05/sources/l05_poc.move`](../pocs/l05/sources/l05_poc.move)

### Local Validation

```bash
cd pocs/l05
./run.sh
```

Local validation results:
- `l05::l05_poc::final_redeemer_can_be_forced_to_leave_one_unit` passed

## Validation Status
Verified.

- Verification method: standalone Move harness + raw terminal output
- Reproduction materials directory: [`pocs/l05`](../pocs/l05)

## Detailed Reproduction Chain
The complete reproduction materials are:

- [`README.md`](../pocs/l05/README.md)
- [`Move.toml`](../pocs/l05/Move.toml)
- [`run.sh`](../pocs/l05/run.sh)
- [`results/l05_poc.output.txt`](../pocs/l05/results/l05_poc.output.txt)
- [`sources/l05_poc.move`](../pocs/l05/sources/l05_poc.move)

The following is excerpted from the corresponding PoC validation report, including the local environment, executed commands, raw output, and conclusion:

### Conclusion

The standalone Move harness confirms that:

- When `reserve_ceil = 1`
- The final redeemer cannot withdraw all cash because the remaining-reserve check fails
- The transaction succeeds only after taking one unit less

### Target Code Paths

- [`sui-move-contract/contracts/protocol/sources/internal/market/reserve.move#L190`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/market/reserve.move#L190)
- [`sui-move-contract/contracts/protocol/sources/internal/market/reserve.move#L312`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/market/reserve.move#L312)
- [`sui-move-contract/contracts/protocol/sources/internal/market/reserve.move#L602`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/market/reserve.move#L602)

Harness code:
- [`./sources/l05_poc.move`](../pocs/l05/sources/l05_poc.move)

### Local Reproduction

Script executed:
- [`run.sh`](../pocs/l05/run.sh)

Raw output:
- [`results/l05_poc.output.txt`](../pocs/l05/results/l05_poc.output.txt)

Command run:

```bash
cd pocs/l05
sui move test l05_poc --gas-limit 200000000
```

### Actual Output

```text
Running Move unit tests
[ PASS    ] l05::l05_poc::final_redeemer_can_be_forced_to_leave_one_unit
Test result: OK. Total tests: 1; passed: 1; failed: 0
```

### What the Harness Proves

- The final redeemer cannot reduce cash to zero
- One dust unit is forcibly left in the pool

## Loss Estimation and Impact Amplification
Forcing the final redeemer to leave one unit of underlying behind looks small, but it breaks the expectation that a pool can be fully drained and adds operational branches in some management or migration scenarios. This is primarily a precision and boundary-behavior flaw rather than a major economic vulnerability.

## Mitigation
- Use a more consistent rounding strategy in the final redemption path, so `int_mul` and `cash_reserve.ceil()` do not compound.
- Or allow reserve dust below one unit to be cleaned up when the pool is near full withdrawal.
