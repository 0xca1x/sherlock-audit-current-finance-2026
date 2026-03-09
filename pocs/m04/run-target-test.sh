#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/../.." && pwd)"
WORKDIR="$ROOT_DIR/target_repo/sui-move-contract/contracts/protocol"
OUTPUT_FILE="$ROOT_DIR/pocs/m04/results/test_pool_reward_manager_cancel_and_close.output.txt"

cd "$WORKDIR"
sui move test test_pool_reward_manager_cancel_and_close --gas-limit 200000000 | tee "$OUTPUT_FILE"
