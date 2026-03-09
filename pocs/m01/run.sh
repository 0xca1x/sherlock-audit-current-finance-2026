#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/../.." && pwd)"
WORKDIR="$ROOT_DIR/target_repo/sui-move-contract/contracts/protocol"
OUTPUT_FILE="$ROOT_DIR/pocs/m01/results/test_flash_loan_fee_different_across_groups.output.txt"

cd "$WORKDIR"
sui move test test_flash_loan_fee_different_across_groups --gas-limit 200000000 | tee "$OUTPUT_FILE"
