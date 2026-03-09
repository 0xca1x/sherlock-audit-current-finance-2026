#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/../.." && pwd)"
WORKDIR="$ROOT_DIR/pocs/l02"
OUTPUT_FILE="$ROOT_DIR/pocs/l02/results/l02_poc.output.txt"

cd "$WORKDIR"
sui move test l02_poc --gas-limit 200000000 | tee "$OUTPUT_FILE"
