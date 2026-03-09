module m12::m12_poc;

use math::float::{Self, Decimal};

public struct Decision has copy, drop, store {
    bypass_close_factor: bool,
    max_repay: Decimal,
}

fun adl_decision(
    target_debt_value: Decimal,
    adl_close_factor: Decimal,
    market_close_factor_bypass_min_value: u64,
): Decision {
    if (target_debt_value.le(float::from(market_close_factor_bypass_min_value))) {
        return Decision {
            bypass_close_factor: true,
            max_repay: target_debt_value,
        }
    };

    Decision {
        bypass_close_factor: false,
        max_repay: target_debt_value.mul(adl_close_factor),
    }
}

#[test]
fun small_debt_bypasses_adl_close_factor() {
    let target_debt = float::from(80);
    let adl_close_factor = float::from_quotient(25, 100);

    let decision = adl_decision(target_debt, adl_close_factor, 100);
    assert!(decision.bypass_close_factor, 1);
    assert!(decision.max_repay.eq(float::from(80)), 2);
}

#[test]
fun larger_debt_obeys_adl_close_factor() {
    let target_debt = float::from(200);
    let adl_close_factor = float::from_quotient(25, 100);

    let decision = adl_decision(target_debt, adl_close_factor, 100);
    assert!(!decision.bypass_close_factor, 3);
    assert!(decision.max_repay.eq(float::from(50)), 4);
}
