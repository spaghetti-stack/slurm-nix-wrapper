#!/usr/bin/env bash

set -euo pipefail

cd "$(dirname "$0")/.."
source ./srun-wrapper-lib.sh

join_by_nul() {
  local out=""
  local item
  for item in "$@"; do
    out+="${item}"$'\0'
  done
  printf '%s' "$out"
}

assert_arrays() {
  local label="$1"
  shift
  local expected_name="$1"
  shift
  local actual_name="$1"
  shift

  local -n expected_ref="$expected_name"
  local -n actual_ref="$actual_name"

  if [ "$(join_by_nul "${expected_ref[@]}")" != "$(join_by_nul "${actual_ref[@]}")" ]; then
    echo "FAIL: $label"
    echo "expected: ${expected_ref[*]}"
    echo "actual:   ${actual_ref[*]}"
    exit 1
  fi
}

run_case() {
  local label="$1"
  shift
  local expected_srun_name="$1"
  shift
  local expected_cmd_name="$1"
  shift

  split_srun_args "$@"
  assert_arrays "$label (srun)" "$expected_srun_name" SRUN_ARGS
  assert_arrays "$label (cmd)" "$expected_cmd_name" CMD_ARGS
}

expected_srun=(--nodes=2 --ntasks=2)
expected_cmd=(rpc-server --host 0.0.0.0 --port 50052)
run_case "long equals" expected_srun expected_cmd \
  --nodes=2 --ntasks=2 rpc-server --host 0.0.0.0 --port 50052

expected_srun=(--nodes 2 --ntasks 2)
expected_cmd=(rpc-server --host 0.0.0.0 --port 50052)
run_case "long separate" expected_srun expected_cmd \
  --nodes 2 --ntasks 2 rpc-server --host 0.0.0.0 --port 50052

expected_srun=(-N2 -n2)
expected_cmd=(rpc-server --host 0.0.0.0)
run_case "short attached" expected_srun expected_cmd \
  -N2 -n2 rpc-server --host 0.0.0.0

expected_srun=(-N 2 -n 2)
expected_cmd=(rpc-server --host 0.0.0.0)
run_case "short separate" expected_srun expected_cmd \
  -N 2 -n 2 rpc-server --host 0.0.0.0

expected_srun=(--nodes=2 --ntasks=2)
expected_cmd=(rpc-server --host 0.0.0.0)
run_case "explicit separator" expected_srun expected_cmd \
  --nodes=2 --ntasks=2 -- rpc-server --host 0.0.0.0

expected_srun=(--nodes=1 --pty)
expected_cmd=(bash -lc "echo hi")
run_case "flag plus command" expected_srun expected_cmd \
  --nodes=1 --pty bash -lc "echo hi"

expected_srun=(--nodes=2 --ntasks=2)
expected_cmd=()
run_case "no command" expected_srun expected_cmd \
  --nodes=2 --ntasks=2

echo "All srun wrapper tests passed."
