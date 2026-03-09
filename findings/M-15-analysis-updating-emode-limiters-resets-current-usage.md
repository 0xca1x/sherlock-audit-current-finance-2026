# M-15 Updating an EMode limiter resets current usage, so parameter changes can instantly reset the risk window

## Severity
Medium

## Proposed Title
Operators will reset live market limiter usage when emode parameter updates rebuild limiter state

## Summary
When deposit or borrow limiter parameters are updated in EMode, the protocol does not modify the existing limiter in place. Instead, it rebuilds a brand-new limiter through `new_from_struct()`. This clears the accumulated `outflow_segments` and current usage inside the active window.

As a result, if an admin updates limiter parameters while usage is already high, even if the new and old limits are identical, the protocol instantly zeroes current-window usage and lets users borrow or withdraw up to the full limit again.

## Root Cause
- In [`emode.move:206-218`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/market/emode.move#L206), `update_limiter()` directly replaces `deposit` and `borrow` with `limiter::new_from_struct(...)`.
- In [`emode.move:258-259`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/market/emode.move#L258), the generic `update()` path also rebuilds the limiter.
- `new_from_struct()` creates a fresh segment state instead of preserving old usage while only changing limit or window parameters.

## Internal Pre-conditions
1. An emode group currently has high limiter usage accumulated.
2. The admin updates limiter parameters before that usage naturally decays away.

## External Pre-conditions
1. No special external conditions are required; a normal parameter update is enough.

## Attack Path
1. The emode group is already near or at its limit.
2. The admin updates the limiter.
3. During the update, the protocol rebuilds the limiter and clears current usage.
4. Users immediately regain extra borrow or withdraw capacity that should not exist.

## Impact
- If admins update limiters during a volatile period, they can unintentionally reset a borrow or withdraw window that was already near saturation back to zero usage.
- Attackers or arbitrageurs can immediately borrow or withdraw up to the full limit again after the update and exceed the intended rolling cap.
- This is a classic parameter-switch window risk. No code-privilege escalation is required, only observation of governance or operations.

## Evidence
- Updating the limiter rebuilds the whole limiter: [`emode.move:206-218`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/market/emode.move#L206)
- `update()` also rebuilds the limiter: [`emode.move:243-259`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/market/emode.move#L243)
- Admins can update emode parameters live: [`emode_admin.move:119-140`](../target_repo/sui-move-contract/contracts/protocol/sources/entry_points/admin/emode.move#L119)

## PoC
### Single-Finding PoC Materials
- [`pocs/m15/README.md`](../pocs/m15/README.md)
- [`pocs/m15/run.sh`](../pocs/m15/run.sh)
- [`pocs/m15/results/m15_poc.output.txt`](../pocs/m15/results/m15_poc.output.txt)
- [`pocs/m15/sources/m15_poc.move`](../pocs/m15/sources/m15_poc.move)

### Local Validation

```bash
cd pocs/m15
./run.sh
```

Local validation results:
- `m15::m15_poc::replacing_limiter_resets_usage_even_if_limit_is_unchanged` passed
- `m15::m15_poc::without_reset_same_extra_outflow_would_fail` passed

### What the PoC Proves
- First consume `900 / 1000`
- After the admin rebuilds the limiter, usage becomes `0 / 1000`
- Therefore another `1000` can be borrowed or withdrawn within the same window

## Validation Status
Verified.

- Verification method: standalone Move harness + raw terminal output
- Reproduction materials directory: [`pocs/m15`](../pocs/m15)

## Detailed Reproduction Chain
The complete reproduction materials are:

- [`README.md`](../pocs/m15/README.md)
- [`Move.toml`](../pocs/m15/Move.toml)
- [`run.sh`](../pocs/m15/run.sh)
- [`results/m15_poc.output.txt`](../pocs/m15/results/m15_poc.output.txt)
- [`sources/m15_poc.move`](../pocs/m15/sources/m15_poc.move)

The following is excerpted from the corresponding PoC validation report, including the local environment, executed commands, raw output, and conclusion:

### Conclusion

The standalone Move harness confirms that:

- Limiter usage is first consumed to `900 / 1000`
- After the admin replaces the limiter structure, usage immediately returns to `0 / 1000`
- Even if the limit does not change, the same window can still consume another full `1000`

### Target Code Paths

- [`sui-move-contract/contracts/protocol/sources/internal/market/emode.move#L206`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/market/emode.move#L206)
- [`sui-move-contract/contracts/protocol/sources/internal/market/emode.move#L243`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/market/emode.move#L243)
- [`sui-move-contract/contracts/protocol/sources/entry_points/admin/emode.move#L119`](../target_repo/sui-move-contract/contracts/protocol/sources/entry_points/admin/emode.move#L119)

Harness code:
- [`./sources/m15_poc.move`](../pocs/m15/sources/m15_poc.move)

### Local Reproduction

Script executed:
- [`run.sh`](../pocs/m15/run.sh)

Raw output:
- [`results/m15_poc.output.txt`](../pocs/m15/results/m15_poc.output.txt)

Command run:

```bash
cd pocs/m15
sui move test m15_poc --gas-limit 200000000
```

### Actual Output

```text
Running Move unit tests
[ PASS    ] m15::m15_poc::replacing_limiter_resets_usage_even_if_limit_is_unchanged
[ PASS    ] m15::m15_poc::without_reset_same_extra_outflow_would_fail
Test result: OK. Total tests: 2; passed: 2; failed: 0
```

### What the Harness Proves

- If parameter updates are implemented by rebuilding the limiter, usage is erased together with the old struct
- A usage reset directly enlarges repeated borrow or withdraw capacity within the same time window

## Loss Estimation and Impact Amplification
Updating limiter parameters should be a risk-maintenance action, but the current implementation also clears current usage. As a result, an emode group that was already near or at its cap instantly regains full available quota after the update. The upper bound of the loss depends on the additional borrow or withdraw volume that occurs during that same window.

## Mitigation
- Preserve current usage when updating limiter parameters and modify only limit or time-window configuration.
- If the limiter must be rebuilt, explicitly migrate the old window usage into the new structure.
- Parameter updates should expose "usage reset" semantics in emitted events and require pausing related operations in governance procedures.
