#!/usr/bin/env bash
set -euo pipefail

root_dir=$(cd "$(dirname "$0")/.." && pwd)
contract="$root_dir/contracts/BalanceSnapshot.sol"
out_dir="$root_dir/build"

command -v solc >/dev/null 2>&1 || {
  echo "solc is required" >&2
  exit 1
}

mkdir -p "$out_dir"
solc --version
solc --bin --abi "$contract" -o "$out_dir"
