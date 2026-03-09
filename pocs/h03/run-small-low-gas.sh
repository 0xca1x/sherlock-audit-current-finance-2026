#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/../.." && pwd)"
WORKDIR="$ROOT_DIR/pocs/h03"
OUTPUT_FILE="$ROOT_DIR/pocs/h03/results/small-low-gas.output.txt"

cd "$WORKDIR"
sui move test small_obligation_scan_works --gas-limit 20000000 | tee "$OUTPUT_FILE"
