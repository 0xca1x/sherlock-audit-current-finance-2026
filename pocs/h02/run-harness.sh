#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/../.." && pwd)"
WORKDIR="$ROOT_DIR/pocs/h02/harness"
OUTPUT_FILE="$ROOT_DIR/pocs/h02/results/harness-test.output.txt"

cd "$WORKDIR"
sui move test --gas-limit 200000000 | tee "$OUTPUT_FILE"
