# M-06 The rate limiter only refunds the current segment, so real inflows across time windows are lost

## Severity
Medium

## Proposed Title
Repayers will leave stale limiter usage against future borrowers when refunds only credit the current segment

## Summary
The protocol's limiter records outflow by time segment, but `reduce_outflow()` only modifies the current segment. If borrowing happens in the previous segment and repayment happens in the next one, the real funds have already returned, but the limiter statistics are not reduced. This can artificially pin borrow or withdraw capacity and create a false DoS on capital actions.

## Root Cause
- In [`limiter.move:100-116`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/market/limiter.move#L100), `reduce_outflow()` only locates the current segment based on `now`.
- It does not track which segment recorded the original outflow, and it does not refund historical segments.
- The protocol uses it to refund the borrow limiter at [`market.move:483`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/market/market.move#L483), and to refund the deposit limiter at [`market.move:298`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/market/market.move#L298).

## Internal Pre-conditions
1. The asset has a borrow limiter or deposit limiter enabled.
2. The user's outflow and return flow cross a segment boundary.

## External Pre-conditions
1. The user first borrows or withdraws.
2. The user repays or deposits back in the next segment.

## Attack Path
1. A user or attacker creates heavy outflow in segment A.
2. In segment B, they repay or deposit back.
3. The protocol only offsets the return flow against segment B, while the outflow recorded in segment A remains.
4. Total usage for the current window stays artificially high.
5. New borrows or withdrawals are rejected by the limiter even though the real funds have already returned.

## Impact
- Funds that have already returned in reality do not immediately release borrow or withdraw quota.
- Users can fully repay and still be unable to borrow again right away.
- An attacker can exploit time windows to mass-create "stuck limiter usage" and cheaply grief hot assets.

## Evidence
- Only the current segment is refunded: [`limiter.move:100-116`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/market/limiter.move#L100)
- Borrow refund callsite: [`market.move:483`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/market/market.move#L483)
- Deposit refund callsite: [`market.move:298`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/market/market.move#L298)

## PoC
### Single-Finding PoC Materials
- [`pocs/m06/README.md`](../pocs/m06/README.md)
- [`pocs/m06/run.sh`](../pocs/m06/run.sh)
- [`pocs/m06/results/m06_poc.output.txt`](../pocs/m06/results/m06_poc.output.txt)
- [`pocs/m06/sources/m06_poc.move`](../pocs/m06/sources/m06_poc.move)

### Local Validation

Command run:

```bash
cd pocs/m06
./run.sh
```

Local validation results:
- `m06::m06_poc::repay_in_later_segment_does_not_release_prior_borrow_usage` passed
- `m06::m06_poc::stuck_usage_blocks_new_borrow_even_after_full_repay` passed

### What the PoC Proves
- The limit is fully used in segment A
- It is fully repaid in segment B
- Usage still remains at the full value
- New borrowing in the same segment B is still rejected by the limiter

## Validation Status
Verified.

- Verification method: standalone Move harness + raw terminal output
- Reproduction materials directory: [`pocs/m06`](../pocs/m06)

## Detailed Reproduction Chain
The complete reproduction materials are:

- [`README.md`](../pocs/m06/README.md)
- [`Move.toml`](../pocs/m06/Move.toml)
- [`run.sh`](../pocs/m06/run.sh)
- [`results/m06_poc.output.txt`](../pocs/m06/results/m06_poc.output.txt)
- [`sources/m06_poc.move`](../pocs/m06/sources/m06_poc.move)

The following is excerpted from the corresponding PoC validation report, including the local environment, executed commands, raw output, and conclusion:

### Conclusion

The standalone Move harness confirms that:

- The outflow is booked in `segment A`
- When the inflow returns in `segment B`, only the current segment is reduced
- The old usage in `segment A` is never released
- Even after the user has fully returned the funds, new borrows can still be rejected by the limiter

### Target Code Paths

- [`sui-move-contract/contracts/protocol/sources/internal/market/limiter.move#L100`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/market/limiter.move#L100)
- [`sui-move-contract/contracts/protocol/sources/internal/market/market.move#L298`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/market/market.move#L298)
- [`sui-move-contract/contracts/protocol/sources/internal/market/market.move#L483`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/market/market.move#L483)

Harness code:
- [`./sources/m06_poc.move`](../pocs/m06/sources/m06_poc.move)

### Local Reproduction

Script executed:
- [`run.sh`](../pocs/m06/run.sh)

Raw output:
- [`results/m06_poc.output.txt`](../pocs/m06/results/m06_poc.output.txt)

Command run:

```bash
cd pocs/m06
sui move test m06_poc --gas-limit 200000000
```

### Actual Output

```text
Running Move unit tests
[ PASS    ] m06::m06_poc::repay_in_later_segment_does_not_release_prior_borrow_usage
[ PASS    ] m06::m06_poc::stuck_usage_blocks_new_borrow_even_after_full_repay
Test result: OK. Total tests: 2; passed: 2; failed: 0
```

### What the Harness Proves

- `100` is fully borrowed in segment A
- The full `100` is repaid in segment B
- Current usage still remains `100`
- Subsequent new borrows continue to be rejected by the limiter

This directly matches the root cause: the real funds have returned, but limiter occupancy was not released.

## Loss Estimation and Impact Amplification
When refunds only reduce the current segment and ignore historical segments, the protocol keeps treating already-returned capacity as still occupied. The direct result is false borrow or withdraw throttling. The loss is mainly reduced usable liquidity, failed transactions, and lower protocol throughput; in severe cases it can affect large users and liquidators.

## Mitigation
- In the limiter, record which segment each outflow belongs to and reduce that same segment when the funds return.
- Or switch to a sliding-window design based on decaying cumulative usage instead of fixed "refund only the current segment" semantics.
