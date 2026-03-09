#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/../.." && pwd)"
WORKDIR="$ROOT_DIR/pocs/h03"
OUTPUT_FILE="$ROOT_DIR/pocs/h03/results/large-low-gas.output.txt"

cd "$WORKDIR"
sui move test large_obligation_scan_works_with_high_gas --gas-limit 20000000 | tee "$OUTPUT_FILE"
