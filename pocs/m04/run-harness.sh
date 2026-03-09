#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/../.." && pwd)"
WORKDIR="$ROOT_DIR/pocs/m04"
OUTPUT_FILE="$ROOT_DIR/pocs/m04/results/m04_poc.output.txt"

cd "$WORKDIR"
sui move test m04_poc --gas-limit 200000000 | tee "$OUTPUT_FILE"
