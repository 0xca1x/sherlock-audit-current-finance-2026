module l05::l05_poc;

fun can_withdraw_after_reserve_check(cash: u64, reserve_ceil: u64, amount: u64): bool {
    if (cash < amount) {
        return false
    };
    cash - amount >= reserve_ceil
}

#[test]
fun final_redeemer_can_be_forced_to_leave_one_unit() {
    let cash = 30_000;
    let reserve_ceil = 1;

    assert!(!can_withdraw_after_reserve_check(cash, reserve_ceil, 30_000), 0);
    assert!(can_withdraw_after_reserve_check(cash, reserve_ceil, 29_999), 1);
}
