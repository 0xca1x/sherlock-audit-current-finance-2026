#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/../.." && pwd)"
WORKDIR="$ROOT_DIR/pocs/m05"
OUTPUT_FILE="$ROOT_DIR/pocs/m05/results/m05_poc.output.txt"

cd "$WORKDIR"
sui move test m05_poc --gas-limit 200000000 | tee "$OUTPUT_FILE"
