#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/../.." && pwd)"
WORKDIR="$ROOT_DIR/pocs/m02"
OUTPUT_FILE="$ROOT_DIR/pocs/m02/results/flash_loan_creates_intermediate_accounting_mismatch.output.txt"

cd "$WORKDIR"
sui move test flash_loan_creates_intermediate_accounting_mismatch --gas-limit 200000000 | tee "$OUTPUT_FILE"
