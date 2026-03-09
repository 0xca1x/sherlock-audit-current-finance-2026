#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/../.." && pwd)"
WORKDIR="$ROOT_DIR/pocs/l03"
OUTPUT_FILE="$ROOT_DIR/pocs/l03/results/l03_poc.output.txt"

cd "$WORKDIR"
sui move test l03_poc --gas-limit 200000000 | tee "$OUTPUT_FILE"
