# M-05 The EMA/spot tolerance check uses spot as the denominator, making it one-sidedly loose

## Severity
Medium

## Proposed Title
Attackers will exploit asymmetric EMA-spot tolerance checks against the protocol when divergence is normalized by spot

## Summary
`get_price_with_check()` is intended to limit divergence between `EMA` and `spot`, but the implementation always uses `spot` as the denominator regardless of which side is larger. As a result, when `spot > EMA`, the protocol actually allows a larger deviation than the configured threshold, weakening oracle-disagreement protection for borrow and withdraw paths.

## Root Cause
- In [`user.move:41-58`](../target_repo/sui-move-contract/contracts/x_oracle/sources/entry_points/user.move#L41), both branches of `abs_diff` divide by `spot_price_value`.
- This makes the divergence calculation asymmetric between `spot > EMA` and `spot < EMA`.
- The protocol then returns `ema_price_value` as the actual price, so this check is effectively a risk-control gate for whether the operation may continue. Once the gate becomes one-sidedly loose, borrow and withdraw paths continue even when the nominal threshold has been exceeded.

## Internal Pre-conditions
1. The borrow or withdraw risk-control path for the asset depends on `get_price_with_check()`.
2. The market has configured a non-zero `ema_spot_tolerance` for the asset.

## External Pre-conditions
1. The oracle experiences a short-lived upside deviation where `spot > EMA`.
2. The deviation is slightly above the admin's intended EMA-relative threshold but still below the value obtained when dividing by `spot`.

## Attack Path
1. The attacker waits for or causes a short-lived deviation where `spot > EMA`.
2. The actual deviation relative to EMA has already exceeded the configured threshold.
3. Because the protocol computes `|EMA-spot| / spot`, the check still passes.
4. The borrow or withdraw path continues instead of aborting as the nominal design suggests.

## Impact
- Oracle-disagreement protection on borrow and withdraw paths is weakened in one direction.
- On volatile assets, this increases the window where operations should be paused but still proceed.
- Combined with H-02, this further amplifies protocol inconsistency during EMA/spot divergence.

## Evidence
- Divergence-check implementation: [`user.move:41-58`](../target_repo/sui-move-contract/contracts/x_oracle/sources/entry_points/user.move#L41)
- Borrow/withdraw risk control relies on checked prices: [`market.move:1170-1208`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/market/market.move#L1170), [`market.move:1252-1295`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/market/market.move#L1252)

## PoC
### Single-Finding PoC Materials
- [`pocs/m05/README.md`](../pocs/m05/README.md)
- [`pocs/m05/run.sh`](../pocs/m05/run.sh)
- [`pocs/m05/results/m05_poc.output.txt`](../pocs/m05/results/m05_poc.output.txt)
- [`pocs/m05/sources/m05_poc.move`](../pocs/m05/sources/m05_poc.move)

### Local Validation

Command run:

```bash
cd pocs/m05
./run.sh
```

Local validation results:
- `m05::m05_poc::upside_spot_deviation_can_slip_past_nominal_tolerance` passed
- `m05::m05_poc::downside_spot_deviation_is_stricter` passed

### What the PoC Proves
Under `EMA = 100`, `spot = 111`, and tolerance `10%`:
- Current protocol formula: `|111 - 100| / 111 = 9.91%`, so it passes
- If interpreted as an EMA-relative deviation: `|111 - 100| / 100 = 11%`, so it should reject

This shows that the current implementation is one-sidedly loose in the `spot > EMA` direction.

## Validation Status
Verified.

- Verification method: standalone Move harness + raw terminal output
- Reproduction materials directory: [`pocs/m05`](../pocs/m05)

## Detailed Reproduction Chain
The complete reproduction materials are:

- [`README.md`](../pocs/m05/README.md)
- [`Move.toml`](../pocs/m05/Move.toml)
- [`run.sh`](../pocs/m05/run.sh)
- [`results/m05_poc.output.txt`](../pocs/m05/results/m05_poc.output.txt)
- [`sources/m05_poc.move`](../pocs/m05/sources/m05_poc.move)

The following is excerpted from the corresponding PoC validation report, including the local environment, executed commands, raw output, and conclusion:

### Conclusion

The standalone Move harness confirms that:

- The current protocol formula always uses `spot` as the denominator
- When `spot > EMA`, the protocol-measured deviation becomes smaller than the EMA-relative deviation
- As a result, an upside spot deviation that nominally exceeds the threshold can still pass the check

### Target Code Paths

- [`sui-move-contract/contracts/x_oracle/sources/entry_points/user.move#L41`](../target_repo/sui-move-contract/contracts/x_oracle/sources/entry_points/user.move#L41)
- [`sui-move-contract/contracts/x_oracle/sources/entry_points/user.move#L56`](../target_repo/sui-move-contract/contracts/x_oracle/sources/entry_points/user.move#L56)

Harness code:
- [`./sources/m05_poc.move`](../pocs/m05/sources/m05_poc.move)

### Local Reproduction

Script executed:
- [`run.sh`](../pocs/m05/run.sh)

Raw output:
- [`results/m05_poc.output.txt`](../pocs/m05/results/m05_poc.output.txt)

Command run:

```bash
cd pocs/m05
sui move test m05_poc --gas-limit 200000000
```

### Actual Output

```text
Running Move unit tests
[ PASS    ] m05::m05_poc::downside_spot_deviation_is_stricter
[ PASS    ] m05::m05_poc::upside_spot_deviation_can_slip_past_nominal_tolerance
Test result: OK. Total tests: 2; passed: 2; failed: 0
```

### What the Harness Proves

Under `EMA = 100`, `spot = 111`, and tolerance `10%`:

- Current protocol formula: `|111 - 100| / 111 = 9.91%`
- EMA-relative interpretation: `|111 - 100| / 100 = 11%`

In other words, the same input is accepted by the current implementation but would be rejected under the more intuitive EMA-relative tolerance interpretation.

## Loss Estimation and Impact Amplification
An asymmetric tolerance check means some price deviations are blocked only in one direction while the opposite direction still reaches risk-control or liquidation-related paths. The loss magnitude depends on the deviation direction, the asset's volatility, and the transaction size that is incorrectly accepted. This usually manifests as risk-control inconsistency from mispricing rather than an immediate protocol wipeout.

## Mitigation
- Change the divergence metric to a symmetric definition, for example by dividing by `ema`, `max(ema, spot)`, or `min(ema, spot)` under an explicit policy.
- Explicitly document the mathematical definition of "tolerance" in both code and docs so implementation and risk expectations do not diverge.
