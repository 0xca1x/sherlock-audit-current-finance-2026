module m05::m05_poc;

use math::float::{Self, Decimal};

public fun protocol_diff(ema: Decimal, spot: Decimal): Decimal {
    if (ema.gt(spot)) {
        ema.sub(spot).div(spot)
    } else {
        spot.sub(ema).div(spot)
    }
}

public fun ema_relative_diff(ema: Decimal, spot: Decimal): Decimal {
    if (ema.gt(spot)) {
        ema.sub(spot).div(ema)
    } else {
        spot.sub(ema).div(ema)
    }
}

#[test]
fun upside_spot_deviation_can_slip_past_nominal_tolerance() {
    let ema = float::from(100);
    let spot = float::from(111);
    let tolerance = float::from_quotient(10, 100);

    let protocol = protocol_diff(ema, spot);
    let strict = ema_relative_diff(ema, spot);

    assert!(protocol.le(tolerance), 0);
    assert!(strict.gt(tolerance), 1);
}

#[test]
fun downside_spot_deviation_is_stricter() {
    let ema = float::from(100);
    let spot = float::from(90);
    let tolerance = float::from_quotient(10, 100);

    let protocol = protocol_diff(ema, spot);
    let strict = ema_relative_diff(ema, spot);

    assert!(protocol.gt(tolerance), 2);
    assert!(strict.le(tolerance), 3);
}
