# L-02 Empty obligations cannot be closed, causing long-term state bloat

## Severity
Low

## Proposed Title
Users will leave permanent state bloat in the protocol when empty obligations cannot be closed

## Summary
After a user creates an obligation through `enter_market`, there is still no close or recycle path even if the position later has no debt, no cTokens, and no claimable rewards. As the user count grows, obligation objects accumulate permanently in the market.

## Root Cause
- In [`enter_market.move:31-69`](../target_repo/sui-move-contract/contracts/protocol/sources/entry_points/lending/enter_market.move#L31), the protocol creates and returns a new `ObligationOwnerCap`.
- In [`market.move:237-242`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/market/market.move#L237), the new obligation is inserted into the `ObjectTable`.
- No corresponding `close_obligation`, `remove_obligation`, or `destroy_empty_obligation` path was found in scope.

## Internal Pre-conditions
1. A user has created an obligation and later cleared all debt and deposits.
2. The protocol does not provide an entry point to close an empty obligation.

## External Pre-conditions
1. No special external conditions are required; normal usage that returns to an empty position is enough.

## Attack Path
1. A user enters the market and creates an obligation.
2. The user later repays all debt and withdraws all collateral.
3. The obligation becomes an empty object, but the protocol has no close path.
4. The object remains in storage permanently.

## Impact
- Market state grows permanently as usage increases.
- Combined with liquidity mining, queries, and management scripts, this increases long-term maintenance cost and gas pressure.
- Under high-frequency address strategies or Sybil behavior, an attacker can cheaply amplify state bloat.

## Evidence
- Creation entry point: [`enter_market.move:31-69`](../target_repo/sui-move-contract/contracts/protocol/sources/entry_points/lending/enter_market.move#L31)
- Stored in market: [`market.move:237-242`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/market/market.move#L237)
- No corresponding close path exists in scope

## PoC
### Single-Finding PoC Materials
- [`pocs/l02/README.md`](../pocs/l02/README.md)
- [`pocs/l02/run.sh`](../pocs/l02/run.sh)
- [`pocs/l02/results/l02_poc.output.txt`](../pocs/l02/results/l02_poc.output.txt)
- [`pocs/l02/sources/l02_poc.move`](../pocs/l02/sources/l02_poc.move)

### Local Validation

```bash
cd pocs/l02
./run.sh
```

Local validation results:
- `l02::l02_poc::empty_obligation_still_has_no_close_path` passed

### What the PoC Proves
- An empty obligation state can exist
- But there is no corresponding close entry point in the model
- This matches the state-machine gap in the target protocol: create exists, destroy does not

## Validation Status
Verified.

- Verification method: standalone Move harness + raw terminal output
- Reproduction materials directory: [`pocs/l02`](../pocs/l02)

## Detailed Reproduction Chain
The complete reproduction materials are:

- [`README.md`](../pocs/l02/README.md)
- [`Move.toml`](../pocs/l02/Move.toml)
- [`run.sh`](../pocs/l02/run.sh)
- [`results/l02_poc.output.txt`](../pocs/l02/results/l02_poc.output.txt)
- [`sources/l02_poc.move`](../pocs/l02/sources/l02_poc.move)

The following is excerpted from the corresponding PoC validation report, including the local environment, executed commands, raw output, and conclusion:

### Conclusion

The code paths and minimal Move harness confirm that:

- The obligation creation path exists
- No matching close / remove / destroy path exists in scope
- Therefore, even after an obligation becomes empty, there is still no external path to close it

### Target Code Paths

- [`sui-move-contract/contracts/protocol/sources/entry_points/lending/enter_market.move#L31`](../target_repo/sui-move-contract/contracts/protocol/sources/entry_points/lending/enter_market.move#L31)
- [`sui-move-contract/contracts/protocol/sources/internal/market/market.move#L237`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/market/market.move#L237)

Harness code:
- [`./sources/l02_poc.move`](../pocs/l02/sources/l02_poc.move)

### Local Reproduction

Script executed:
- [`run.sh`](../pocs/l02/run.sh)

Raw output:
- [`results/l02_poc.output.txt`](../pocs/l02/results/l02_poc.output.txt)

Command run:

```bash
cd pocs/l02
sui move test l02_poc --gas-limit 200000000
```

### Actual Output

```text
Running Move unit tests
[ PASS    ] l02::l02_poc::empty_obligation_still_has_no_close_path
Test result: OK. Total tests: 1; passed: 1; failed: 0
```

### What the Harness Proves

- An empty obligation state can naturally exist
- But the model has no corresponding close path
- This matches the target protocol's state-machine issue of "create without reclaim"

## Loss Estimation and Impact Amplification
The main consequence of an empty obligation being uncloseable is long-term storage bloat, state pollution, and query noise. The cost of a single object is low, but as the number of users grows, the protocol accumulates more and more objects that no longer have economic meaning yet still cannot be reclaimed.

## Mitigation
- Add `close_obligation` gated by:
  - no debt
  - no cTokens
  - no unclaimed rewards
  - the caller holds the matching `ObligationOwnerCap`
- Remove the `ObjectTable` entry and destroy the empty object when those conditions are met.
