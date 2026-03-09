#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/../.." && pwd)"
WORKDIR="$ROOT_DIR/target_repo/sui-move-contract/contracts/protocol"
OUTPUT_DIR="$ROOT_DIR/pocs/h01/results"
OUTPUT_FILE="$OUTPUT_DIR/can_create_referral_code_test.output.txt"

mkdir -p "$OUTPUT_DIR"
cd "$WORKDIR"
sui move test can_create_referral_code_test --gas-limit 200000000 | tee "$OUTPUT_FILE"
