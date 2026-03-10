#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
WORKDIR="$ROOT_DIR/m17"
OUTPUT_FILE="$WORKDIR/results/m17_poc.output.txt"

cd "$WORKDIR"
sui move test --gas-limit 200000000 | tee "$OUTPUT_FILE"
