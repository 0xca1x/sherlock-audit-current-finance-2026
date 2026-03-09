module h03::h03_poc;

use math::float::{Self, Decimal};

public struct Observation has copy, drop, store {
    debt_asset_count: u64,
    collateral_asset_count: u64,
    combined_score: Decimal,
}

public fun protocol_like_obligation_scan(
    debt_values: vector<u64>,
    debt_weights_bps: vector<u64>,
    collateral_values: vector<u64>,
    collateral_factors_bps: vector<u64>,
): Observation {
    assert!(debt_values.length() == debt_weights_bps.length(), 0);
    assert!(collateral_values.length() == collateral_factors_bps.length(), 1);

    let weighted_debt = scan_weighted(debt_values, debt_weights_bps);
    let weighted_collateral = scan_weighted(collateral_values, collateral_factors_bps);

    Observation {
        debt_asset_count: debt_weights_bps.length(),
        collateral_asset_count: collateral_factors_bps.length(),
        combined_score: weighted_collateral.sub(weighted_debt),
    }
}

fun scan_weighted(values: vector<u64>, weights_bps: vector<u64>): Decimal {
    let mut total = float::zero();
    let (mut i, n) = (0, values.length());

    while (i < n) {
        let value = *values.borrow(i);
        let weight = *weights_bps.borrow(i);
        let weighted = float::from(value).mul(float::from_quotient(weight, 10_000));
        total = total.add(weighted);
        i = i + 1;
    };

    total
}

public fun make_values(n: u64, base: u64): vector<u64> {
    let mut out = vector[];
    let mut i = 0;
    while (i < n) {
        out.push_back(base + i);
        i = i + 1;
    };
    out
}

public fun make_constant_weights(n: u64, weight_bps: u64): vector<u64> {
    let mut out = vector[];
    let mut i = 0;
    while (i < n) {
        out.push_back(weight_bps);
        i = i + 1;
    };
    out
}

#[test]
fun small_obligation_scan_works() {
    let debts = make_values(2, 100);
    let debt_weights = make_constant_weights(2, 11_000);
    let collaterals = make_values(2, 300);
    let collateral_factors = make_constant_weights(2, 7_000);

    let out = protocol_like_obligation_scan(debts, debt_weights, collaterals, collateral_factors);
    assert!(out.debt_asset_count == 2, 2);
    assert!(out.collateral_asset_count == 2, 3);
}

#[test]
fun large_obligation_scan_works_with_high_gas() {
    let debts = make_values(1500, 100);
    let debt_weights = make_constant_weights(1500, 11_000);
    let collaterals = make_values(1500, 3000);
    let collateral_factors = make_constant_weights(1500, 7_000);

    let out = protocol_like_obligation_scan(debts, debt_weights, collaterals, collateral_factors);
    assert!(out.debt_asset_count == 1500, 4);
    assert!(out.collateral_asset_count == 1500, 5);
}
