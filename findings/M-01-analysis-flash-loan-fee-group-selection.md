# M-01 Flash loan fees are determined by an externally supplied EMode group

## Severity
Medium

## Proposed Title
Whitelisted integrators will underpay flash-loan fees to the protocol by choosing the cheapest emode group

## Summary
The flash loan fee is not derived from trusted internal state. Instead, it is determined by the externally supplied `emode_group`. If the same asset is configured in multiple emode groups, different whitelisted callers can deliberately choose the group with the lowest fee and reduce protocol fee revenue over time.

## Root Cause
- In [`flash_loan.move:126-146`](../target_repo/sui-move-contract/contracts/protocol/sources/entry_points/lending/flash_loan.move#L126), the entry point directly accepts an `emode_group` parameter.
- In [`market.move:810-814`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/market/market.move#L810), the fee is read from `borrow_emode_group(emode_group)`.
- The flash loan itself is not bound to any obligation, and no internal state requires it to belong to any specific group.

## Internal Pre-conditions
1. The same asset has different flash loan fee configurations across multiple emode groups.
2. The attacker or integrator holds the `flash_loan` whitelist permission.

## External Pre-conditions
1. The corresponding asset pool has sufficient liquidity.

## Attack Path
1. The admin configures multiple emode groups for the same asset.
2. A whitelisted integrator always chooses the lowest-fee group when initiating a flash loan.
3. The protocol accepts that group and charges the lower fee.
4. The attacker saves fees over time.

## Impact
- Protocol fee revenue falls below the intended design.
- The EMode fee-isolation design is bypassed by integrator routing behavior.

## Evidence
- Core fee-fetching logic: [`market.move:795-818`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/market/market.move#L795)
- Existing tests already prove that the same asset can have different fees across different groups: [`emode_test.move:695-845`](../target_repo/sui-move-contract/contracts/protocol/tests/integration/test_cases/emode_test.move#L695)

## PoC
### Single-Finding PoC Materials
- [`pocs/m01/README.md`](../pocs/m01/README.md)
- [`pocs/m01/run.sh`](../pocs/m01/run.sh)
- [`pocs/m01/results/test_flash_loan_fee_different_across_groups.output.txt`](../pocs/m01/results/test_flash_loan_fee_different_across_groups.output.txt)

### Local Validation

```bash
cd pocs/m01
./run.sh
```

Local validation results:
- `protocol::emode_test::test_flash_loan_fee_different_across_groups` passed

### What the PoC Proves
- The same asset `USDC` has different flash loan fees under different `emode group`s
- The flash loan fee is not uniquely determined by the asset itself
- A whitelisted caller can continuously underpay fees on the same asset simply by selecting the cheaper group

## Validation Status
Verified.

- Verification method: existing integration test from the target repository + raw terminal output
- Reproduction materials directory: [`pocs/m01`](../pocs/m01)

## Detailed Reproduction Chain
The complete reproduction materials are:

- [`README.md`](../pocs/m01/README.md)
- [`run.sh`](../pocs/m01/run.sh)
- [`results/test_flash_loan_fee_different_across_groups.output.txt`](../pocs/m01/results/test_flash_loan_fee_different_across_groups.output.txt)

The following is excerpted from the corresponding PoC validation report, including the local environment, executed commands, raw output, and conclusion:

### Conclusion

The existing integration test in the target repository confirms that:

- The same asset `USDC` can map to different flash loan fees under different `emode group`s
- The flash loan entry point allows the caller to explicitly pass `emode_group`
- Therefore a whitelisted integrator can deliberately select the lower-fee group when borrowing the same asset

This shows that the fee is not derived from trusted internal state, but is instead routed by an external parameter.

### Target Code Paths

### Externally Supplied Group
- [`sui-move-contract/contracts/protocol/sources/entry_points/lending/flash_loan.move#L126`](../target_repo/sui-move-contract/contracts/protocol/sources/entry_points/lending/flash_loan.move#L126)

### Fee Read by Group
- [`sui-move-contract/contracts/protocol/sources/internal/market/market.move#L795`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/market/market.move#L795)
- [`sui-move-contract/contracts/protocol/sources/internal/market/market.move#L810`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/market/market.move#L810)

### Original Repository Test
- [`sui-move-contract/contracts/protocol/tests/integration/test_cases/emode_test.move#L695`](../target_repo/sui-move-contract/contracts/protocol/tests/integration/test_cases/emode_test.move#L695)

### Local Reproduction

Script executed:
- [`run.sh`](../pocs/m01/run.sh)

Raw output:
- [`results/test_flash_loan_fee_different_across_groups.output.txt`](../pocs/m01/results/test_flash_loan_fee_different_across_groups.output.txt)

Command run:

```bash
cd target_repo/sui-move-contract/contracts/protocol
sui move test test_flash_loan_fee_different_across_groups --gas-limit 200000000
```

### Actual Output

```text
Running Move unit tests
[ PASS    ] protocol::emode_test::test_flash_loan_fee_different_across_groups
Test result: OK. Total tests: 1; passed: 1; failed: 0
```

### What the Test Proves

This test already proves that:

1. The same asset can belong to multiple `emode group`s
2. Different `group`s really can have different flash loan fees
3. Fee calculation depends on the caller-supplied `emode_group`

Therefore, a whitelisted integrator does not need to change the asset or obligation. It only needs to choose the cheaper group to keep underpaying fees.

## Loss Estimation and Impact Amplification
The loss per flash loan is the difference between the fee the protocol should have collected and the fee it actually collects. As long as the same asset belongs to multiple emode groups with different fees, a whitelisted integrator can keep choosing the lowest-fee path. The single-loan difference may be small, but under high-frequency arbitrage, rebalancing, and aggregator flow, protocol revenue leaks linearly with cumulative borrowed volume.

## Mitigation
- Make the flash loan fee a single asset-level parameter.
- Or force the protocol to use one default group.
- Do not let an external parameter decide the final fee tier for the same asset.
