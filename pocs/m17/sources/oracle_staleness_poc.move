module m17::m17_poc;

const ORACLE_DELAY_TOLERANCE_MS: u64 = 5_000;
const PYTH_DELAY_TOLERANCE_S: u64 = 30;

fun protocol_price_is_fresh(last_updated_s: u64, now_ms: u64): bool {
    let age_ms = now_ms - last_updated_s * 1000;
    age_ms <= ORACLE_DELAY_TOLERANCE_MS
}

fun pyth_price_is_fresh(last_updated_s: u64, now_s: u64): bool {
    last_updated_s >= now_s - PYTH_DELAY_TOLERANCE_S && last_updated_s <= now_s
}

fun borrow_or_withdraw_path(last_updated_s: u64, now_ms: u64): bool {
    protocol_price_is_fresh(last_updated_s, now_ms)
}

fun liquidation_eligibility_path(last_updated_s: u64, now_ms: u64): bool {
    protocol_price_is_fresh(last_updated_s, now_ms)
}

fun query_path(last_updated_s: u64, now_ms: u64): bool {
    protocol_price_is_fresh(last_updated_s, now_ms)
}

#[test]
fun six_second_old_price_is_valid_for_pyth_but_stale_for_protocol() {
    let last_updated_s = 100;
    let now_s = 106;
    let now_ms = 106_000;

    assert!(pyth_price_is_fresh(last_updated_s, now_s), 1);
    assert!(!protocol_price_is_fresh(last_updated_s, now_ms), 2);
}

#[test]
fun five_second_old_price_is_still_accepted_by_protocol() {
    let last_updated_s = 100;
    let now_ms = 105_000;

    assert!(protocol_price_is_fresh(last_updated_s, now_ms), 1);
}

#[test]
fun stale_price_blocks_borrow_and_withdraw_paths() {
    let last_updated_s = 100;
    let now_ms = 106_000;

    assert!(!borrow_or_withdraw_path(last_updated_s, now_ms), 1);
}

#[test]
fun stale_price_blocks_liquidation_and_query_paths() {
    let last_updated_s = 100;
    let now_ms = 106_000;

    assert!(!liquidation_eligibility_path(last_updated_s, now_ms), 1);
    assert!(!query_path(last_updated_s, now_ms), 2);
}
