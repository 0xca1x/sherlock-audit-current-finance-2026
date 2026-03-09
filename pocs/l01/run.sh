#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/../.." && pwd)"
WORKDIR="$ROOT_DIR/pocs/l01"
OUTPUT_FILE="$ROOT_DIR/pocs/l01/results/l01_poc.output.txt"

cd "$WORKDIR"
sui move test l01_poc --gas-limit 200000000 | tee "$OUTPUT_FILE"
