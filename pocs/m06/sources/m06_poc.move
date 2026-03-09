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
