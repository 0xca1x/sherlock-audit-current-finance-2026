#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/../.." && pwd)"
WORKDIR="$ROOT_DIR/pocs/h02"
OUTPUT_FILE="$ROOT_DIR/pocs/h02/results/simulation.output.txt"

cd "$WORKDIR"
./simulate_seize_delta.sh 100 500 1 1000 600 6 8 1 | tee "$OUTPUT_FILE"
