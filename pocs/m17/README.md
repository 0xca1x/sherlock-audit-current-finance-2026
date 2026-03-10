# M17 PoC Validation Report

## Finding

Users and liquidators will hit avoidable oracle-stale reverts when the protocol keeps a five-second freshness window over thirty-second Pyth data

Related issue file:
- [`findings/M-17-issue-default-oracle-freshness-window-is-too-narrow.md`](../../findings/M-17-issue-default-oracle-freshness-window-is-too-narrow.md)

## Conclusion

This harness isolates the protocol freshness check and the upstream Pyth freshness check. It proves that a price that is still valid under the Pyth adaptor's thirty-second freshness rule becomes stale for protocol execution after only six seconds under the default oracle freshness setting. It also maps the same stale condition onto borrow, withdraw, liquidation, and query paths because they all rely on the same execution-side price freshness gate.

Key implementation details:
- `protocol_price_is_fresh()` reproduces the five-second default `price_delay_tolerance_ms` check used by the protocol.
- `pyth_price_is_fresh()` reproduces the thirty-second `PRICE_FEED_DELAY_SECONDS` rule enforced by the adaptor.
- `six_second_old_price_is_valid_for_pyth_but_stale_for_protocol` proves the exact mismatch.
- `stale_price_blocks_borrow_and_withdraw_paths` and `stale_price_blocks_liquidation_and_query_paths` map that stale condition onto the user-facing execution paths.

## Reproduction

1. Run the following command:
```bash
cd pocs/m17 && ./run.sh
```

## Expected Result

The output below is the expected result of the reproduction.

## Raw Output

m17_poc.output.txt:
```text
INCLUDING DEPENDENCY MoveStdlib
INCLUDING DEPENDENCY Sui
BUILDING m17
Running Move unit tests
[ PASS    ] m17::m17_poc::five_second_old_price_is_still_accepted_by_protocol
[ PASS    ] m17::m17_poc::six_second_old_price_is_valid_for_pyth_but_stale_for_protocol
[ PASS    ] m17::m17_poc::stale_price_blocks_borrow_and_withdraw_paths
[ PASS    ] m17::m17_poc::stale_price_blocks_liquidation_and_query_paths
Test result: OK. Total tests: 4; passed: 4; failed: 0
```
