module m16::m16_poc;

fun ensure_not_under_circuit_break(is_triggered: bool) {
    assert!(!is_triggered, 0);
}

#[test]
fun normal_market_allows_repay_path() {
    ensure_not_under_circuit_break(false);
}

#[test]
#[expected_failure(abort_code = 0, location = m16::m16_poc)]
fun circuit_break_blocks_repay_path() {
    ensure_not_under_circuit_break(true);
}
