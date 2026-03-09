#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/../.." && pwd)"
WORKDIR="$ROOT_DIR/pocs/m13"
OUTPUT_FILE="$ROOT_DIR/pocs/m13/results/m13_poc.output.txt"

cd "$WORKDIR"
sui move test m13_poc --gas-limit 200000000 | tee "$OUTPUT_FILE"
