module m14::m14_poc;

use math::float::{Self, Decimal};

const EEMA_SPOT_TOO_DIFFERENT: u64 = 0;

fun price_with_check(ema: Decimal, spot: Decimal, max_diff_allowed: Decimal): Decimal {
    let abs_diff = if (ema.gt(spot)) {
        ema.sub(spot).div(spot)
    } else {
        spot.sub(ema).div(spot)
    };

    assert!(abs_diff.le(max_diff_allowed), EEMA_SPOT_TOO_DIFFERENT);
    ema
}

fun liquidation_collateral_value_uses_unchecked_ema(
    collateral_amount: Decimal,
    ema_price: Decimal,
    liquidation_factor: Decimal,
): Decimal {
    collateral_amount.mul(ema_price).mul(liquidation_factor)
}

#[test]
#[expected_failure(abort_code = 0, location = m14::m14_poc)]
fun checked_path_rejects_large_ema_spot_divergence() {
    let ema = float::from(100);
    let spot = float::from(140);
    let tolerance = float::from_quotient(10, 100);

    let _ = price_with_check(ema, spot, tolerance);
}

#[test]
fun liquidation_path_can_flag_position_unsafe_even_when_spot_view_has_recovered() {
    let debt_value = float::from(80);
    let collateral_amount = float::from(1);
    let liquidation_factor = float::from_quotient(75, 100);

    let ema_collateral_price = float::from(100);
    let recovered_spot_price = float::from(140);

    let unchecked_liquidation_value = liquidation_collateral_value_uses_unchecked_ema(
        collateral_amount,
        ema_collateral_price,
        liquidation_factor,
    );
    assert!(unchecked_liquidation_value.eq(float::from(75)), 1);
    assert!(debt_value.gt(unchecked_liquidation_value), 2);

    let spot_view_value = collateral_amount.mul(recovered_spot_price).mul(liquidation_factor);
    assert!(spot_view_value.eq(float::from(105)), 3);
    assert!(spot_view_value.gt(debt_value), 4);
}
