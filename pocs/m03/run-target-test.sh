#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/../.." && pwd)"
WORKDIR="$ROOT_DIR/target_repo/sui-move-contract/contracts/protocol"
OUTPUT_FILE="$ROOT_DIR/pocs/m03/results/generate_referral_code_already_exists_test.output.txt"

cd "$WORKDIR"
sui move test generate_referral_code_already_exists_test --gas-limit 200000000 | tee "$OUTPUT_FILE"
