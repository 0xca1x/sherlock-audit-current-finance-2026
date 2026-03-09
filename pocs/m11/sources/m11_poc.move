module m11::m11_poc;

use math::float::{Self, Decimal};

fun checked_price(ema: Decimal, spot: Decimal, tolerance: Decimal): Decimal {
    let diff = if (ema.gt(spot)) {
        ema.sub(spot).div(spot)
    } else {
        spot.sub(ema).div(spot)
    };
    assert!(diff.le(tolerance), 0);
    ema
}

fun query_price(ema: Decimal): Decimal {
    ema
}

fun query_total_debt(stored_borrow_amount: Decimal): Decimal {
    stored_borrow_amount
}

fun refreshed_total_debt(stored_borrow_amount: Decimal, old_index: Decimal, new_index: Decimal): Decimal {
    stored_borrow_amount.mul(new_index).div(old_index)
}

#[test]
fun query_path_returns_price_without_guard() {
    let ema = float::from(100);
    let raw = query_price(ema);
    assert!(raw.eq(float::from(100)), 1);
}

#[test]
fun query_total_debt_can_understate_refreshed_debt() {
    let stored = float::from(1000);
    let old_index = float::from(1);
    let new_index = float::from_quotient(110, 100);

    let query = query_total_debt(stored);
    let refreshed = refreshed_total_debt(stored, old_index, new_index);

    assert!(query.eq(float::from(1000)), 2);
    assert!(refreshed.eq(float::from(1100)), 3);
    assert!(refreshed.gt(query), 4);
}

#[test]
#[expected_failure]
fun checked_execution_rejects_same_divergent_price() {
    let ema = float::from(100);
    let spot = float::from(140);
    let tolerance = float::from_quotient(10, 100);

    let _ = checked_price(ema, spot, tolerance);
}
