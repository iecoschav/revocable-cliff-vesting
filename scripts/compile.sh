#!/usr/bin/env bash
set -euo pipefail

root_dir=$(cd "$(dirname "$0")/.." && pwd)
out_dir="$root_dir/build"
contract="$root_dir/contracts/RevocableCliffVesting.sol"

mkdir -p "$out_dir"
solc --bin --abi --outdir "$out_dir" "$contract"
printf 'compiled %s\n' "$contract"
