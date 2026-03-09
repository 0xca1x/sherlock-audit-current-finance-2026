# M-12 ADL-specific close factors can still be overridden by the market-wide small-debt exemption

## Severity
Medium

## Proposed Title
Liquidators will bypass ADL close-factor intent for borrowers when small-debt market thresholds override ADL settings

## Summary
The ADL path allows admins to configure a dedicated `close_factor` for forced deleveraging, but `handle_debt_auto_deleverage()` and `handle_collateral_auto_deleverage()` still feed the market-wide `close_factor_bypass_min_value` into the same `ensure_liquidate_borrow_allowed()` logic. As a result, for small debts, the custom ADL close factor may not apply at all and silently degrade into 100% liquidatability.

## Root Cause
- In [`market.move:556`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/market/market.move#L556) and [`market.move:623`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/market/market.move#L623), the ADL path directly reuses the market-wide `close_factor_bypass_min_value`.
- In [`market.move:1005-1006`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/market/market.move#L1005), if the target debt asset value is below that threshold, the code skips close-factor checking entirely.
- The logic treats normal liquidation and ADL identically and does not provide an ADL-specific switch or stricter semantics.

## Internal Pre-conditions
1. The admin has configured an ADL close factor.
2. The market-wide `close_factor_bypass_min_value` is above the small debt being processed.

## External Pre-conditions
1. No special external conditions are required; any ADL debt below the bypass threshold can trigger it.

## Attack Path
1. The admin expects ADL to respect its dedicated close factor.
2. A small debt enters the ADL path.
3. The market-wide bypass threshold hits first and overrides the ADL close factor.
4. The debt is handled in full rather than at the ADL-intended fraction.

## Impact
- Admins may believe they configured ADL to seize only a portion, but for small debts that is not true in practice.
- The meaning of ADL parameters is silently overridden by a market-wide threshold, reducing predictability.
- On multi-debt or small-debt positions, this can increase the force of ADL liquidations.

## Evidence
- ADL debt path inherits the market threshold: [`market.move:556`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/market/market.move#L556)
- ADL collateral path inherits the market threshold: [`market.move:623`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/market/market.move#L623)
- Small debts directly bypass close factor: [`market.move:1005-1006`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/market/market.move#L1005)

## PoC
### Single-Finding PoC Materials
- [`pocs/m12/README.md`](../pocs/m12/README.md)
- [`pocs/m12/run.sh`](../pocs/m12/run.sh)
- [`pocs/m12/results/m12_poc.output.txt`](../pocs/m12/results/m12_poc.output.txt)
- [`pocs/m12/sources/m12_poc.move`](../pocs/m12/sources/m12_poc.move)

### Local Validation

```bash
cd pocs/m12
./run.sh
```

Local validation results:
- `m12::m12_poc::larger_debt_obeys_adl_close_factor` passed
- `m12::m12_poc::small_debt_bypasses_adl_close_factor` passed

### What the PoC Proves
- Small debts directly skip the custom ADL close factor
- Only larger debts actually follow the ADL close factor
- Therefore the ADL parameter is overridden by the market-wide small-debt exemption

## Validation Status
Verified.

- Verification method: standalone Move harness + raw terminal output
- Reproduction materials directory: [`pocs/m12`](../pocs/m12)

## Detailed Reproduction Chain
The complete reproduction materials are:

- [`README.md`](../pocs/m12/README.md)
- [`Move.toml`](../pocs/m12/Move.toml)
- [`run.sh`](../pocs/m12/run.sh)
- [`results/m12_poc.output.txt`](../pocs/m12/results/m12_poc.output.txt)
- [`sources/m12_poc.move`](../pocs/m12/sources/m12_poc.move)

The following is excerpted from the corresponding PoC validation report, including the local environment, executed commands, raw output, and conclusion:

### Conclusion

The minimal Move harness confirms that:

- When the target debt is smaller than the market-wide `close_factor_bypass_min_value`
- The ADL custom `close_factor` is skipped directly
- Only larger debts are actually limited by the ADL close factor

### Target Code Paths

- [`sui-move-contract/contracts/protocol/sources/internal/market/market.move#L556`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/market/market.move#L556)
- [`sui-move-contract/contracts/protocol/sources/internal/market/market.move#L623`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/market/market.move#L623)
- [`sui-move-contract/contracts/protocol/sources/internal/market/market.move#L1005`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/market/market.move#L1005)

Harness code:
- [`./sources/m12_poc.move`](../pocs/m12/sources/m12_poc.move)

### Local Reproduction

Script executed:
- [`run.sh`](../pocs/m12/run.sh)

Raw output:
- [`results/m12_poc.output.txt`](../pocs/m12/results/m12_poc.output.txt)

Command run:

```bash
cd pocs/m12
sui move test m12_poc --gas-limit 200000000
```

### Actual Output

```text
Running Move unit tests
[ PASS    ] m12::m12_poc::larger_debt_obeys_adl_close_factor
[ PASS    ] m12::m12_poc::small_debt_bypasses_adl_close_factor
Test result: OK. Total tests: 2; passed: 2; failed: 0
```

### What the Harness Proves

- Small debts bypass the ADL close factor directly
- Large debts are the only ones that truly apply the ADL close factor
- Therefore the market-wide threshold silently overrides the intended meaning of ADL parameters

## Loss Estimation and Impact Amplification
Even if admins configure a more conservative close factor specifically for ADL, the market-wide `close_factor_bypass_min_value` can still override it immediately. This causes small debts that should remain constrained by ADL policy to be fully processed instead. The loss materializes as broken ADL risk parameters and unexpectedly aggressive forced liquidation for users.

## Mitigation
- Give ADL its own `close_factor_bypass_min_value`, or explicitly forbid ADL from reusing the normal liquidation small-debt exemption.
- If the design goal of ADL is "strictly follow admin parameters", disable that market-wide bypass on ADL paths.
