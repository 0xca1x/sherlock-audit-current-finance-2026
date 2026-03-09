#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/../.." && pwd)"
WORKDIR="$ROOT_DIR/pocs/m06"
OUTPUT_FILE="$ROOT_DIR/pocs/m06/results/m06_poc.output.txt"

cd "$WORKDIR"
sui move test m06_poc --gas-limit 200000000 | tee "$OUTPUT_FILE"
