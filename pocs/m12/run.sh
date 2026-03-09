#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/../.." && pwd)"
WORKDIR="$ROOT_DIR/pocs/m12"
OUTPUT_FILE="$ROOT_DIR/pocs/m12/results/m12_poc.output.txt"

cd "$WORKDIR"
sui move test m12_poc --gas-limit 200000000 | tee "$OUTPUT_FILE"
