#!/usr/bin/env bash
set -euo pipefail

if [ "$#" -ne 8 ]; then
  cat <<'USAGE'
Usage:
  ./simulate_seize_delta.sh <repay_amount> <liq_incentive_bps> <debt_price> <collateral_price_ema> <collateral_price_spot> <debt_decimals> <collateral_decimals> <exchange_rate>

Example:
  ./simulate_seize_delta.sh 100 500 1 1000 600 6 8 1

Arguments:
  repay_amount            Human-readable repay amount, e.g. 100 USDC
  liq_incentive_bps       Liquidation incentive in bps, e.g. 500 = 5%
  debt_price              Debt asset price in USD
  collateral_price_ema    Collateral EMA price in USD
  collateral_price_spot   Collateral spot price in USD
  debt_decimals           Debt token decimals, e.g. 6 for USDC
  collateral_decimals     Collateral token decimals, e.g. 8 for ETH in this repo tests
  exchange_rate           cToken exchange rate, usually 1 for simple examples
USAGE
  exit 1
fi

repay_amount="$1"
liq_incentive_bps="$2"
debt_price="$3"
collateral_price_ema="$4"
collateral_price_spot="$5"
debt_decimals="$6"
collateral_decimals="$7"
exchange_rate="$8"

awk -v repay_amount="$repay_amount" \
    -v liq_incentive_bps="$liq_incentive_bps" \
    -v debt_price="$debt_price" \
    -v collateral_price_ema="$collateral_price_ema" \
    -v collateral_price_spot="$collateral_price_spot" \
    -v debt_decimals="$debt_decimals" \
    -v collateral_decimals="$collateral_decimals" \
    -v exchange_rate="$exchange_rate" '
function pow10(n,    i, v) {
  v = 1
  for (i = 0; i < n; i++) v *= 10
  return v
}
function seize_ctokens(collateral_price,    repay_base, incentive, debt_value_usd, seize_collateral, seize_ctoken) {
  repay_base = repay_amount * pow10(debt_decimals)
  incentive = 1 + (liq_incentive_bps / 10000)
  debt_value_usd = repay_amount * incentive * debt_price
  seize_collateral = debt_value_usd / collateral_price
  seize_ctoken = seize_collateral / exchange_rate
  return seize_ctoken
}
BEGIN {
  ema_ctokens = seize_ctokens(collateral_price_ema)
  spot_ctokens = seize_ctokens(collateral_price_spot)
  delta = spot_ctokens - ema_ctokens
  delta_pct = (delta / ema_ctokens) * 100

  printf("Repay amount                : %.8f\n", repay_amount)
  printf("Liquidation incentive       : %.4f%%\n", liq_incentive_bps / 100)
  printf("Debt price                  : $%.8f\n", debt_price)
  printf("Collateral EMA price        : $%.8f\n", collateral_price_ema)
  printf("Collateral spot price       : $%.8f\n", collateral_price_spot)
  printf("Exchange rate               : %.8f\n", exchange_rate)
  printf("\n")
  printf("Seize using EMA collateral  : %.12f cTokens\n", ema_ctokens)
  printf("Seize using spot collateral : %.12f cTokens\n", spot_ctokens)
  printf("Extra cTokens seized        : %.12f\n", delta)
  printf("Relative increase           : %.6f%%\n", delta_pct)
}
'