module l04::l04_poc;

use math::float::{Self, Decimal};

fun query_debt_amount(current_debt: Decimal): u64 {
    current_debt.floor()
}

fun amount_needed_to_fully_clear(current_debt: Decimal): u64 {
    current_debt.ceil()
}

#[test]
fun query_floor_can_understate_repay_all_amount() {
    let current_debt = float::from_quotient(1009, 10);

    assert!(query_debt_amount(current_debt) == 100, 0);
    assert!(amount_needed_to_fully_clear(current_debt) == 101, 1);
}

#[test]
fun exact_integer_debt_has_no_gap() {
    let current_debt = float::from(100);

    assert!(query_debt_amount(current_debt) == 100, 2);
    assert!(amount_needed_to_fully_clear(current_debt) == 100, 3);
}
