# M-13 The first referral binding can be permanently hijacked by whitelisted integrators

## Severity
Medium

## Proposed Title
Whitelisted integrators will permanently hijack user referral attribution by taking the first binding slot

## Summary
The `referral` referee binding is "write once, effective forever". But the place where the first binding actually happens is not a standalone user-confirmed entry point. It happens in the flash-loan repayment path through `maybe_referral_code`.

As a result, if a whitelisted integrator holds `PackageCallerCap` and can initiate the flash loan flow on behalf of a user, it can silently pass its own referral code the first time the user interacts and permanently bind that user to the integrator's rebate relationship. Even if the user later wants to use another referrer, the protocol only reuses the first code written.

## Root Cause
- In [`flash_loan.move:120`](../target_repo/sui-move-contract/contracts/protocol/sources/entry_points/lending/flash_loan.move#L120), the protocol directly calls `referral.try_map_referral_code(ctx.sender(), maybe_referral_code)` during repayment.
- In [`referral.move:211-227`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/referral.move#L211), if `referee_to_code` does not yet contain a record, the passed code is permanently written. Once written, later calls always return the old code and never allow overwriting.
- The binding has no extra "user explicitly confirms referrer" step, and there is no revoke or rebind mechanism.

## Internal Pre-conditions
1. The target user has not yet bound a referral code.
2. A whitelisted integrator can submit the first relevant transaction for the user.

## External Pre-conditions
1. No special external conditions are required; it is enough for the user to go through that integration entry point for the first time.

## Attack Path
1. The user enters the relevant transaction flow through a whitelisted integrator for the first time.
2. The integrator includes its own referral code in the transaction.
3. The protocol permanently writes the user's first referral binding into state.
4. Even if the user later switches entry points, rebate attribution continues to flow to the integrator that bound first.

## Impact
- Whitelisted aggregators, frontends, or compromised integrators can permanently bind users to their own referral codes.
- All future rebate distribution can be hijacked by that binding, distorting real referral attribution and user economics.
- Because the binding is irreversible, once it happens it cannot be fixed without an upgrade or manual state migration.

## Evidence
- The flash-loan repayment path directly consumes an externally supplied referral code: [`flash_loan.move:97-123`](../target_repo/sui-move-contract/contracts/protocol/sources/entry_points/lending/flash_loan.move#L97)
- After the first binding, the old code is reused forever: [`referral.move:206-229`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/referral.move#L206)

## PoC
### Single-Finding PoC Materials
- [`pocs/m13/README.md`](../pocs/m13/README.md)
- [`pocs/m13/run.sh`](../pocs/m13/run.sh)
- [`pocs/m13/results/m13_poc.output.txt`](../pocs/m13/results/m13_poc.output.txt)
- [`pocs/m13/sources/m13_poc.move`](../pocs/m13/sources/m13_poc.move)

### Local Validation

```bash
cd pocs/m13
./run.sh
```

Local validation results:
- `m13::m13_poc::first_integrator_can_permanently_hijack_referral_binding` passed
- `m13::m13_poc::later_calls_without_referral_still_reuse_hijacked_code` passed

### What the PoC Proves
- Once the attacker code is passed the first time, the binding takes effect immediately
- On the second call, even if another code is passed or no code is passed at all, the protocol still reuses the attacker's first-bound code

## Validation Status
Verified.

- Verification method: standalone Move harness + raw terminal output
- Reproduction materials directory: [`pocs/m13`](../pocs/m13)

## Detailed Reproduction Chain
The complete reproduction materials are:

- [`README.md`](../pocs/m13/README.md)
- [`Move.toml`](../pocs/m13/Move.toml)
- [`run.sh`](../pocs/m13/run.sh)
- [`results/m13_poc.output.txt`](../pocs/m13/results/m13_poc.output.txt)
- [`sources/m13_poc.move`](../pocs/m13/sources/m13_poc.move)

The following is excerpted from the corresponding PoC validation report, including the local environment, executed commands, raw output, and conclusion:

### Conclusion

The standalone Move harness confirms that:

- The first referral code ever passed is permanently written into the binding
- Even if other codes are passed later, or no code is passed at all, the protocol always reuses the first binding result
- Therefore a whitelisted integrator can silently hijack referral attribution the first time a user interacts

### Target Code Paths

- [`sui-move-contract/contracts/protocol/sources/entry_points/lending/flash_loan.move#L120`](../target_repo/sui-move-contract/contracts/protocol/sources/entry_points/lending/flash_loan.move#L120)
- [`sui-move-contract/contracts/protocol/sources/internal/referral.move#L206`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/referral.move#L206)

Harness code:
- [`./sources/m13_poc.move`](../pocs/m13/sources/m13_poc.move)

### Local Reproduction

Script executed:
- [`run.sh`](../pocs/m13/run.sh)

Raw output:
- [`results/m13_poc.output.txt`](../pocs/m13/results/m13_poc.output.txt)

Command run:

```bash
cd pocs/m13
sui move test m13_poc --gas-limit 200000000
```

### Actual Output

```text
Running Move unit tests
[ PASS    ] m13::m13_poc::first_integrator_can_permanently_hijack_referral_binding
[ PASS    ] m13::m13_poc::later_calls_without_referral_still_reuse_hijacked_code
Test result: OK. Total tests: 2; passed: 2; failed: 0
```

### What the Harness Proves

- Once the attacker code is successfully written first, it becomes the permanent bound value
- All later requests reuse that binding
- The user has no on-chain way to rebind

## Loss Estimation and Impact Amplification
The profit from a first-bound referral continues to accrue in all future routed trades, so this is a long-term cash-flow hijack. The attacker does not need to steal principal. It only needs to complete a silent first binding when the user first passes through a whitelisted integrator. The more downstream trading volume the user generates, the larger the cumulative loss.

## Mitigation
- Do not silently complete permanent referral binding inside the flash-loan repayment path.
- Split "bind first referrer" into a standalone entry point that the user actively calls and explicitly confirms.
- If the current design must remain, at least allow a one-time rebind or require the passed code to match a value explicitly confirmed by the user's signature.
