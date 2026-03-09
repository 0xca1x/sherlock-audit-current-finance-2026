module m07::m07_poc;

use math::u64;

public fun protocol_pow10(decimals: u8): u64 {
    u64::pow10_u64(decimals)
}

#[test]
fun decimals_up_to_18_work() {
    assert!(protocol_pow10(18) == 1_000_000_000_000_000_000, 0);
}

#[test]
#[expected_failure]
fun decimals_above_18_abort_core_math() {
    let _ = protocol_pow10(19);
}
