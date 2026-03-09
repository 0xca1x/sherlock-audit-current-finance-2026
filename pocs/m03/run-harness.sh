#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/../.." && pwd)"
WORKDIR="$ROOT_DIR/pocs/m03"
OUTPUT_FILE="$ROOT_DIR/pocs/m03/results/m03_poc.output.txt"

cd "$WORKDIR"
sui move test m03_poc --gas-limit 200000000 | tee "$OUTPUT_FILE"
