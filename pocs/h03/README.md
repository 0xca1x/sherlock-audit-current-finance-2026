# H03 PoC Validation Report

## Finding

Users and liquidators will be unable to execute core actions as obligation operations scale linearly with asset count

Related issue file:
- [`findings/H-03-issue-obligation-gas-dos.md`](../../findings/H-03-issue-obligation-gas-dos.md)

## Conclusion

The PoC is a minimal harness that reproduces the protocol’s linear scan characteristic instead of rebuilding the full market. It constructs one small obligation and one large obligation, then runs the same scan logic under different gas limits. `small_obligation_scan_works` proves the logic itself is valid, `large_obligation_scan_works_with_high_gas` shows the large case still succeeds when enough gas is available, and the same large test times out at a lower gas limit. That isolates the issue as size-driven gas exhaustion rather than a failed business assertion.

Key implementation details:
- The harness function `protocol_like_obligation_scan(...)` performs the same kind of linear work the protocol does: one full loop over debt assets and one full loop over collateral assets.
- The test `small_obligation_scan_works` uses only `2` debt assets and `2` collateral assets and proves the logic itself is valid.
- The test `large_obligation_scan_works_with_high_gas` uses `1500` debt assets and `1500` collateral assets and proves the same logic still succeeds when enough gas is supplied.
- The same `large_obligation_scan_works_with_high_gas` test is rerun under a lower gas budget, where it times out. This isolates the issue as gas exhaustion caused by input size.

## Target Code Paths

In [`market.move:1086`](../../target_repo/sui-move-contract/contracts/protocol/sources/internal/market/market.move#L1086), [`market.move:1170`](../../target_repo/sui-move-contract/contracts/protocol/sources/internal/market/market.move#L1170), and [`market.move:1252`](../../target_repo/sui-move-contract/contracts/protocol/sources/internal/market/market.move#L1252), the protocol linearly iterates over obligation debt and deposit type vectors instead of bounding or paging the work.

## Reproduction

1. Small obligation / low gas:
```bash
cd pocs/h03 && sui move test small_obligation_scan_works --gas-limit 20000000
```
2. Large obligation / high gas:
```bash
cd pocs/h03 && sui move test large_obligation_scan_works_with_high_gas --gas-limit 200000000
```
3. Large obligation / low gas:
```bash
cd pocs/h03 && sui move test large_obligation_scan_works_with_high_gas --gas-limit 20000000
```

## Expected Result

These results jointly show a gas-driven scalability failure: the same logic is valid, but the large case only remains executable at the higher gas budget.

## Raw Output

large-high-gas.output.txt:
```text
INCLUDING DEPENDENCY MoveStdlib
INCLUDING DEPENDENCY Sui
INCLUDING DEPENDENCY math
BUILDING h03
Running Move unit tests
[ PASS    ] h03::h03_poc::large_obligation_scan_works_with_high_gas
Test result: OK. Total tests: 1; passed: 1; failed: 0
```
large-low-gas.output.txt:
```text
INCLUDING DEPENDENCY MoveStdlib
INCLUDING DEPENDENCY Sui
INCLUDING DEPENDENCY math
BUILDING h03
Running Move unit tests
[ TIMEOUT ] h03::h03_poc::large_obligation_scan_works_with_high_gas

Test failures:

Failures in h03::h03_poc:

┌── large_obligation_scan_works_with_high_gas ──────
│ Test timed out
└──────────────────

Test result: FAILED. Total tests: 1; passed: 0; failed: 1
```
small-low-gas.output.txt:
```text
INCLUDING DEPENDENCY MoveStdlib
INCLUDING DEPENDENCY Sui
INCLUDING DEPENDENCY math
BUILDING h03
Running Move unit tests
[ PASS    ] h03::h03_poc::small_obligation_scan_works
Test result: OK. Total tests: 1; passed: 1; failed: 0
```
