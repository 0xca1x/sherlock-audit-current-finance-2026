# H-02 Independent Move Harness

This package is a minimal, writable Move harness for the H-02 finding.

It reproduces two distinct protocol behaviors:
- the normal guarded pricing path, which rejects excessive EMA/spot divergence
- the liquidation seizure path, which computes collateral seizure from spot price without reusing the same guard

## Run

```bash
cd pocs/h02/harness
sui move test --gas-limit 200000000
```

## Tests

- `spot_path_seizes_more_than_checked_path`
  - recreates the liquidation seizure formula
  - shows that with `EMA = 1000` and `spot = 600`, the spot-based path seizes more cTokens than the EMA-based path

- `checked_price_rejects_large_ema_spot_diff`
  - shows that a checked pricing path would reject a 40% EMA/spot divergence under a 10% tolerance
