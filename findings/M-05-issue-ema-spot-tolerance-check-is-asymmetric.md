# Attackers will exploit asymmetric EMA-spot tolerance checks against the protocol when divergence is normalized by spot

**Severity**: Medium

## Summary
Dividing the EMA/spot difference by spot in both directions will cause asymmetric oracle acceptance for the protocol, as an attacker will benefit from one divergence direction being treated more leniently than the other.

## Root Cause
In [user.move#L41-L58](https://github.com/sherlock-audit/2026-03-currentsui-contest-march-2026-0xca1x/blob/main/sui-move-contract/contracts/x_oracle/sources/entry_points/user.move#L41-L58), the EMA/spot tolerance check divides divergence by spot in both directions, so equivalent upward and downward deviations are not treated symmetrically.

## Internal Pre-conditions
1. The protocol uses the asymmetric EMA/spot tolerance check in an execution-critical path.

## External Pre-conditions
1. EMA and spot diverge in the direction that the current check treats more leniently.

## Attack Path
1. The oracle produces a directional EMA/spot divergence.
2. The protocol applies its asymmetric tolerance rule.
3. One direction of the divergence is allowed into execution while the opposite direction would have been rejected.
4. Risk checks and downstream pricing logic become directionally biased.

## Impact
The protocol can accept trades or liquidations under one price deviation direction that it would reject under the mirror-image deviation, leading to inconsistent risk outcomes and potentially mispriced execution.

## PoC
### PoC Structure
This harness recreates the EMA/spot tolerance comparison logic and feeds it mirrored price deviations. One test shows the downside deviation is rejected more strictly, and the other shows that the upside deviation can pass despite being economically symmetric in magnitude. That demonstrates the asymmetry directly.

### Key Implementation Details
- The harness implements two formulas: `protocol_diff`, which divides by spot, and `ema_relative_diff`, which divides by EMA.
- The test `upside_spot_deviation_can_slip_past_nominal_tolerance` shows the protocol formula accepts a deviation that the stricter EMA-relative formula would reject.
- The test `downside_spot_deviation_is_stricter` shows the reverse direction becomes stricter under the protocol formula.

### Inline Reproduction Details
The following local files were used for reproduction. Their full contents are reproduced inline so the issue remains self-contained.

#### `pocs/m05/run.sh`
```bash
#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/../.." && pwd)"
WORKDIR="$ROOT_DIR/pocs/m05"
OUTPUT_FILE="$ROOT_DIR/pocs/m05/results/m05_poc.output.txt"

cd "$WORKDIR"
sui move test m05_poc --gas-limit 200000000 | tee "$OUTPUT_FILE"
```

#### `pocs/m05/Move.toml`
```toml
[package]
name = "m05"
edition = "2024.beta"

[dependencies]
Sui = { git = "https://github.com/MystenLabs/sui.git", subdir = "crates/sui-framework/packages/sui-framework", rev = "mainnet-v1.64.1", override = true }
math = { local = "../../target_repo/sui-move-contract/contracts/math" }

[addresses]
m05 = "0x0"
```

#### `pocs/m05/sources/m05_poc.move`
```move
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
```

### Reproduction
1. Run the following command:
```bash
cd pocs/m05 && sui move test m05_poc --gas-limit 200000000
```

### Expected Result
The outputs below are the expected results.

### Raw Output
m05_poc.output.txt:
```text
INCLUDING DEPENDENCY MoveStdlib
INCLUDING DEPENDENCY Sui
INCLUDING DEPENDENCY math
BUILDING m05
Running Move unit tests
[ PASS    ] m05::m05_poc::downside_spot_deviation_is_stricter
[ PASS    ] m05::m05_poc::upside_spot_deviation_can_slip_past_nominal_tolerance
Test result: OK. Total tests: 2; passed: 2; failed: 0
```

## Mitigation
Make the EMA/spot tolerance check symmetric and explicitly test both directions around the threshold.
