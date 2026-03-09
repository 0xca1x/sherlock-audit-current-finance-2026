#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/../.." && pwd)"
WORKDIR="$ROOT_DIR/pocs/m09"
OUTPUT_FILE="$ROOT_DIR/pocs/m09/results/m09_poc.output.txt"

cd "$WORKDIR"
sui move test m09_poc --gas-limit 200000000 | tee "$OUTPUT_FILE"
