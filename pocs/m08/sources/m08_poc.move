module m08::m08_poc;

use math::float::{Self, Decimal};

public struct LiquidationDecision has copy, drop, store {
    bypass_close_factor: bool,
    max_repay_if_enforced: Decimal,
}

public fun protocol_decision(
    target_debt_value_usd: Decimal,
    total_debt_value_usd: Decimal,
    total_collateral_value_usd: Decimal,
    close_factor: Decimal,
    close_factor_bypass_min_value: u64,
): LiquidationDecision {
    let bad_debt_threshold = float::from_quotient(101, 100).mul(total_debt_value_usd);
    if (total_collateral_value_usd.le(bad_debt_threshold)) {
        return LiquidationDecision {
            bypass_close_factor: true,
            max_repay_if_enforced: target_debt_value_usd,
        }
    };

    if (target_debt_value_usd.le(float::from(close_factor_bypass_min_value))) {
        return LiquidationDecision {
            bypass_close_factor: true,
            max_repay_if_enforced: target_debt_value_usd,
        }
    };

    LiquidationDecision {
        bypass_close_factor: false,
        max_repay_if_enforced: target_debt_value_usd.mul(close_factor),
    }
}

#[test]
fun per_asset_bypass_allows_full_liquidation_of_split_debts() {
    let close_factor = float::from_quotient(50, 100);
    let bypass_min = 100;

    let debt_a = float::from(99);
    let debt_b = float::from(99);
    let total_debt = debt_a.add(debt_b);
    let collateral = float::from(250);

    let decision_a = protocol_decision(debt_a, total_debt, collateral, close_factor, bypass_min);
    let decision_b = protocol_decision(debt_b, total_debt, collateral, close_factor, bypass_min);

    assert!(decision_a.bypass_close_factor, 0);
    assert!(decision_b.bypass_close_factor, 1);
}

#[test]
fun unsplit_debt_would_have_been_close_factor_limited() {
    let close_factor = float::from_quotient(50, 100);
    let bypass_min = 100;

    let debt = float::from(198);
    let collateral = float::from(250);

    let decision = protocol_decision(debt, debt, collateral, close_factor, bypass_min);
    assert!(!decision.bypass_close_factor, 2);
    assert!(decision.max_repay_if_enforced.eq(float::from(99)), 3);
}
