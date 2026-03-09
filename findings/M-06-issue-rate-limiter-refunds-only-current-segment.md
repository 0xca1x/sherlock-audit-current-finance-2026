# Repayers will leave stale limiter usage against future borrowers when refunds only credit the current segment

**Severity**: Medium

## Summary
Refunding outflow only into the current limiter segment will cause false quota exhaustion for borrowers, as a repayer will return liquidity in a later segment without clearing the segment that recorded the original outflow.

## Root Cause
In [limiter.move#L100-L116](https://github.com/sherlock-audit/2026-03-currentsui-contest-march-2026-0xca1x/blob/main/sui-move-contract/contracts/protocol/sources/internal/market/limiter.move#L100-L116), refunds only credit the current limiter segment instead of the segment where the original outflow was recorded.

## Internal Pre-conditions
1. A limiter tracks usage across rolling segments.
2. Outflow is later offset by inflow or repayment after segments have advanced.

## External Pre-conditions
1. No special external condition is required.

## Attack Path
1. The protocol records outflow into earlier limiter segments.
2. Time advances or the current segment changes.
3. A later inflow or repayment should restore capacity.
4. The limiter only refunds the current segment and ignores historical usage, so available capacity remains understated.

## Impact
Users and liquidators can be falsely denied borrow or withdrawal capacity even though the economic outflow has already been repaid. The practical loss is throughput and liquidity availability rather than direct theft.

## PoC
### PoC Structure
This harness builds a segmented limiter model and records borrowing in one segment, then repayment in a later segment. The tests show that the repayment does not release the original segment’s usage and that the stale usage still blocks new borrow capacity after full repay.

### Key Implementation Details
- The harness stores outflow in rotating limiter segments indexed by time.
- The function `reduce_outflow` only refunds the current segment, not the segment that originally recorded the borrow.
- The test `repay_in_later_segment_does_not_release_prior_borrow_usage` proves usage remains stuck after time advances.
- The test `stuck_usage_blocks_new_borrow_even_after_full_repay` proves the stale usage still blocks a fresh borrow attempt.

### Inline Reproduction Details
The following local files were used for reproduction. Their full contents are reproduced inline so the issue remains self-contained.

#### `pocs/m06/run.sh`
```bash
#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/../.." && pwd)"
WORKDIR="$ROOT_DIR/pocs/m06"
OUTPUT_FILE="$ROOT_DIR/pocs/m06/results/m06_poc.output.txt"

cd "$WORKDIR"
sui move test m06_poc --gas-limit 200000000 | tee "$OUTPUT_FILE"
```

#### `pocs/m06/Move.toml`
```toml
[package]
name = "m06"
edition = "2024.beta"

[dependencies]
Sui = { git = "https://github.com/MystenLabs/sui.git", subdir = "crates/sui-framework/packages/sui-framework", rev = "mainnet-v1.64.1", override = true }
math = { local = "../../target_repo/sui-move-contract/contracts/math" }

[addresses]
m06 = "0x0"
```

#### `pocs/m06/sources/m06_poc.move`
```move
module m06::m06_poc;

public struct Segment has copy, drop, store {
    index: u64,
    value: u64,
}

public struct Limiter has copy, drop, store {
    outflow_limit: u64,
    segment_duration: u64,
    outflow_segments: vector<Segment>,
}

public fun new_limiter(limit: u64, segment_duration: u64, segment_count: u64): Limiter {
    let mut segments = vector[];
    let mut i = 0;
    while (i < segment_count) {
        segments.push_back(Segment { index: i, value: 0 });
        i = i + 1;
    };
    Limiter {
        outflow_limit: limit,
        segment_duration,
        outflow_segments: segments,
    }
}

public fun add_outflow(limiter: &mut Limiter, now: u64, value: u64) {
    let curr = count_current_outflow(limiter, now);
    assert!(curr + value <= limiter.outflow_limit, 0);

    let timestamp_index = now / limiter.segment_duration;
    let curr_index = timestamp_index % limiter.outflow_segments.length();
    let segment = limiter.outflow_segments.borrow_mut(curr_index);
    if (segment.index != timestamp_index) {
        segment.index = timestamp_index;
        segment.value = 0;
    };
    segment.value = segment.value + value;
}

public fun reduce_outflow(limiter: &mut Limiter, now: u64, reduced_value: u64) {
    let timestamp_index = now / limiter.segment_duration;
    let curr_index = timestamp_index % limiter.outflow_segments.length();
    let segment = limiter.outflow_segments.borrow_mut(curr_index);
    if (segment.index != timestamp_index) {
        segment.index = timestamp_index;
        segment.value = 0;
    };

    if (segment.value <= reduced_value) {
        segment.value = 0;
    } else {
        segment.value = segment.value - reduced_value;
    }
}

public fun current_usage(limiter: &Limiter, now: u64): u64 {
    count_current_outflow(limiter, now)
}

fun count_current_outflow(limiter: &Limiter, now: u64): u64 {
    let mut curr_outflow = 0;
    let timestamp_index = now / limiter.segment_duration;
    let (mut i, len) = (0, limiter.outflow_segments.length());
    while (i < len) {
        let segment = limiter.outflow_segments.borrow(i);
        if ((len > timestamp_index) || (segment.index >= (timestamp_index - len + 1))) {
            curr_outflow = curr_outflow + segment.value;
        };
        i = i + 1;
    };
    curr_outflow
}

#[test]
fun repay_in_later_segment_does_not_release_prior_borrow_usage() {
    let mut limiter = new_limiter(100, 10, 3);

    add_outflow(&mut limiter, 0, 100);
    assert!(current_usage(&limiter, 0) == 100, 1);

    reduce_outflow(&mut limiter, 11, 100);
    assert!(current_usage(&limiter, 11) == 100, 2);
}

#[test]
#[expected_failure]
fun stuck_usage_blocks_new_borrow_even_after_full_repay() {
    let mut limiter = new_limiter(100, 10, 3);

    add_outflow(&mut limiter, 0, 100);
    reduce_outflow(&mut limiter, 11, 100);

    add_outflow(&mut limiter, 11, 1);
}
```

### Reproduction
1. Run the following command:
```bash
cd pocs/m06 && sui move test m06_poc --gas-limit 200000000
```

### Expected Result
The outputs below are the expected results.

### Raw Output
m06_poc.output.txt:
```text
INCLUDING DEPENDENCY MoveStdlib
INCLUDING DEPENDENCY Sui
INCLUDING DEPENDENCY math
BUILDING m06
Running Move unit tests
[ PASS    ] m06::m06_poc::repay_in_later_segment_does_not_release_prior_borrow_usage
[ PASS    ] m06::m06_poc::stuck_usage_blocks_new_borrow_even_after_full_repay
Test result: OK. Total tests: 2; passed: 2; failed: 0
```

## Mitigation
Refund the same segments that recorded the outflow, or redesign the limiter so net exposure is tracked consistently across the whole rolling window.
