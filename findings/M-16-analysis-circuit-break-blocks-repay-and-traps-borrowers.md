# M-16 The circuit breaker blocks repay paths and traps borrowers during emergencies

## Severity
Medium

## Proposed Title
Borrowers will remain trapped in risk during circuit-break mode when repay is blocked with risk-increasing actions

## Summary
The protocol's `circuit break` does not pause only risk-increasing actions. It also blocks `repay`. As a result, at the moment when users most need to deleverage actively, compensate debt, and reduce system risk, borrowers cannot repay.

This turns emergency mode from "freeze new risk" into "freeze all position-repair actions". Borrowers can only wait for admins to lift the circuit break while remaining exposed to interest accrual and liquidation risk.

## Root Cause
- In [`repay.move:44`](../target_repo/sui-move-contract/contracts/protocol/sources/entry_points/lending/repay.move#L44), `repay_on_behalf()` directly requires `!market.has_circuit_break_triggered()`.
- `borrow`, `withdraw`, `deposit`, `flash_loan`, and `liquidate` all share the same master switch, but `repay` is a risk-reducing path and should not be treated identically to leverage-increasing paths.
- `claim_reward` is also blocked by the circuit break in [`liquidity_mining.move:42`](../target_repo/sui-move-contract/contracts/protocol/sources/entry_points/lending/liquidity_mining.move#L42), showing that the switch is overly coarse-grained.

## Internal Pre-conditions
1. A market has already triggered, or an admin has manually enabled, the circuit break.
2. The circuit break blocks repay entry points together with everything else.

## External Pre-conditions
1. The market remains volatile and borrowers need to deleverage actively.

## Attack Path
1. The market enters emergency state and the admin enables the circuit break.
2. Borrowers try to repay to reduce risk.
3. The protocol blocks repay together with borrow and withdraw.
4. Borrowers remain exposed to interest accrual and liquidation risk.

## Impact
- Borrowers cannot actively repay, reduce debt, or close positions during emergencies.
- Interest can keep accruing over time while users have no on-chain tool to hedge that risk.
- If admins keep the circuit break active for a long time, the protocol turns emergency pause into a passive penalty on existing users.

## Evidence
- Repay is directly blocked by circuit break: [`repay.move:44`](../target_repo/sui-move-contract/contracts/protocol/sources/entry_points/lending/repay.move#L44)
- Borrow uses the same switch: [`borrow.move:47`](../target_repo/sui-move-contract/contracts/protocol/sources/entry_points/lending/borrow.move#L47)
- Reward claim is also blocked: [`liquidity_mining.move:42`](../target_repo/sui-move-contract/contracts/protocol/sources/entry_points/lending/liquidity_mining.move#L42)
- Admins can trigger or lift the circuit break: [`market_admin.move:88-123`](../target_repo/sui-move-contract/contracts/protocol/sources/entry_points/admin/market.move#L88)

## PoC
### Single-Finding PoC Materials
- [`pocs/m16/README.md`](../pocs/m16/README.md)
- [`pocs/m16/run.sh`](../pocs/m16/run.sh)
- [`pocs/m16/results/m16_poc.output.txt`](../pocs/m16/results/m16_poc.output.txt)
- [`pocs/m16/sources/m16_poc.move`](../pocs/m16/sources/m16_poc.move)

### Local Validation

```bash
cd pocs/m16
./run.sh
```

Local validation results:
- `m16::m16_poc::normal_market_allows_repay_path` passed
- `m16::m16_poc::circuit_break_blocks_repay_path` passed

## Validation Status
Verified.

- Verification method: standalone Move harness + raw terminal output
- Reproduction materials directory: [`pocs/m16`](../pocs/m16)

## Detailed Reproduction Chain
The complete reproduction materials are:

- [`README.md`](../pocs/m16/README.md)
- [`Move.toml`](../pocs/m16/Move.toml)
- [`run.sh`](../pocs/m16/run.sh)
- [`results/m16_poc.output.txt`](../pocs/m16/results/m16_poc.output.txt)
- [`sources/m16_poc.move`](../pocs/m16/sources/m16_poc.move)

The following is excerpted from the corresponding PoC validation report, including the local environment, executed commands, raw output, and conclusion:

### Conclusion

The standalone Move harness confirms that:

- In a normal market state, the repay path is executable
- After circuit break is triggered, the same repay path is rejected directly
- Therefore the current switch does not only stop risk-increasing actions, but also blocks risk-reducing actions

### Target Code Paths

- [`sui-move-contract/contracts/protocol/sources/entry_points/lending/repay.move#L44`](../target_repo/sui-move-contract/contracts/protocol/sources/entry_points/lending/repay.move#L44)
- [`sui-move-contract/contracts/protocol/sources/entry_points/lending/borrow.move#L47`](../target_repo/sui-move-contract/contracts/protocol/sources/entry_points/lending/borrow.move#L47)
- [`sui-move-contract/contracts/protocol/sources/entry_points/lending/liquidity_mining.move#L42`](../target_repo/sui-move-contract/contracts/protocol/sources/entry_points/lending/liquidity_mining.move#L42)

Harness code:
- [`./sources/m16_poc.move`](../pocs/m16/sources/m16_poc.move)

### Local Reproduction

Script executed:
- [`run.sh`](../pocs/m16/run.sh)

Raw output:
- [`results/m16_poc.output.txt`](../pocs/m16/results/m16_poc.output.txt)

Command run:

```bash
cd pocs/m16
sui move test m16_poc --gas-limit 200000000
```

### Actual Output

```text
Running Move unit tests
[ PASS    ] m16::m16_poc::circuit_break_blocks_repay_path
[ PASS    ] m16::m16_poc::normal_market_allows_repay_path
Test result: OK. Total tests: 2; passed: 2; failed: 0
```

### What the Harness Proves

- The repay path directly inherits the same master switch as borrow
- Once the emergency switch is raised, users cannot reduce debt proactively

## Loss Estimation and Impact Amplification
If the circuit break shuts down repay together with everything else, borrowers who want to deleverage voluntarily are locked inside risk. In the short term the protocol may look "risk-frozen", but in practice it blocks the actions most helpful for restoring solvency. If market volatility continues, the loss materializes as extra interest, more bad liquidations, and greater bad-debt exposure.

## Mitigation
- Split the circuit break into finer-grained pause switches.
- At minimum allow:
  - `repay`
  - `repay_on_behalf`
  - safe collateral top-up
  - reward or rebate claim
- Only pause paths that can increase system risk, such as `borrow`, `withdraw`, `flash_loan`, and possibly higher-risk liquidation modes.
