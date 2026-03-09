module h02_harness::h02_poc;

use math::float::{Self, Decimal};

const BPS_DENOMINATOR: u64 = 10_000;
const PRICE_DECIMALS: u8 = 9;

public struct Outcome has copy, drop, store {
    checked_collateral_price: Decimal,
    unchecked_spot_collateral_price: Decimal,
    ema_based_seize_ctokens: Decimal,
    spot_based_seize_ctokens: Decimal,
}

public fun checked_price(ema_price_scaled: u64, spot_price_scaled: u64, max_diff_bps: u64): Decimal {
    let ema = decimal_price(ema_price_scaled);
    let spot = decimal_price(spot_price_scaled);

    let abs_diff = if (ema.gt(spot)) {
        ema.sub(spot).div(spot)
    } else {
        spot.sub(ema).div(spot)
    };

    let max_diff_allowed = float::from_quotient(max_diff_bps, BPS_DENOMINATOR);
    assert!(abs_diff.le(max_diff_allowed), 0);
    ema
}

public fun spot_price(price_scaled: u64): Decimal {
    decimal_price(price_scaled)
}

public fun liquidation_seize_ctokens(
    repay_amount: u64,
    liquidation_incentive_bps: u64,
    debt_price_scaled: u64,
    collateral_price_scaled: u64,
    debt_decimals: u8,
    collateral_decimals: u8,
    exchange_rate: Decimal,
): Decimal {
    let debt_price = decimal_price(debt_price_scaled);
    let collateral_price = decimal_price(collateral_price_scaled);
    let actual_repay_amount = float::from(repay_amount);
    let liquidation_incentive = float::from_quotient(liquidation_incentive_bps, BPS_DENOMINATOR);

    let debt_decimals_factor = math::u64::pow10_u64(debt_decimals);
    let collateral_decimals_factor = math::u64::pow10_u64(collateral_decimals);

    let incentivised_borrow = actual_repay_amount.add(actual_repay_amount.mul(liquidation_incentive));
    let incentivised_borrow_usd = incentivised_borrow.mul(debt_price).div_u64(debt_decimals_factor);
    let seize_collaterals = incentivised_borrow_usd.div(collateral_price).mul_u64(collateral_decimals_factor);
    seize_collaterals.div(exchange_rate)
}

public fun compare_checked_vs_spot(
    repay_amount: u64,
    liquidation_incentive_bps: u64,
    debt_price_scaled: u64,
    collateral_ema_price_scaled: u64,
    collateral_spot_price_scaled: u64,
    debt_decimals: u8,
    collateral_decimals: u8,
    exchange_rate: Decimal,
    max_diff_bps: u64,
): Outcome {
    let checked_collateral_price = checked_price(collateral_ema_price_scaled, collateral_spot_price_scaled, max_diff_bps);
    let unchecked_spot_collateral_price = spot_price(collateral_spot_price_scaled);

    let ema_based_seize_ctokens = liquidation_seize_ctokens(
        repay_amount,
        liquidation_incentive_bps,
        debt_price_scaled,
        collateral_ema_price_scaled,
        debt_decimals,
        collateral_decimals,
        exchange_rate,
    );

    let spot_based_seize_ctokens = liquidation_seize_ctokens(
        repay_amount,
        liquidation_incentive_bps,
        debt_price_scaled,
        collateral_spot_price_scaled,
        debt_decimals,
        collateral_decimals,
        exchange_rate,
    );

    Outcome {
        checked_collateral_price,
        unchecked_spot_collateral_price,
        ema_based_seize_ctokens,
        spot_based_seize_ctokens,
    }
}

fun decimal_price(price_scaled: u64): Decimal {
    float::from_quotient(price_scaled, math::u64::pow10_u64(PRICE_DECIMALS))
}

#[test]
fun spot_path_seizes_more_than_checked_path() {
    let repay_amount = 100 * 10u64.pow(6);
    let liquidation_incentive_bps = 500;
    let debt_price_scaled = 1_000_000_000;
    let collateral_ema_price_scaled = 1_000_000_000_000;
    let collateral_spot_price_scaled = 600_000_000_000;
    let debt_decimals = 6;
    let collateral_decimals = 8;
    let exchange_rate = float::one();

    let out = compare_checked_vs_spot(
        repay_amount,
        liquidation_incentive_bps,
        debt_price_scaled,
        collateral_ema_price_scaled,
        collateral_spot_price_scaled,
        debt_decimals,
        collateral_decimals,
        exchange_rate,
        10_000,
    );

    assert!(out.checked_collateral_price.eq(float::from(1000)), 1);
    assert!(out.unchecked_spot_collateral_price.eq(float::from(600)), 2);
    assert!(out.spot_based_seize_ctokens.gt(out.ema_based_seize_ctokens), 3);
    assert!(out.ema_based_seize_ctokens.eq(float::from_quotient(105, 1000).mul_u64(10u64.pow(8))), 4);
    assert!(out.spot_based_seize_ctokens.eq(float::from_quotient(175, 1000).mul_u64(10u64.pow(8))), 5);
}

#[test]
#[expected_failure]
fun checked_price_rejects_large_ema_spot_diff() {
    let _ = checked_price(
        1_000_000_000_000,
        600_000_000_000,
        1000,
    );
}
