#!/usr/bin/env bash

set -euo pipefail

cd "$(dirname "$0")/.."
source ./sbatch-wrapper-lib.sh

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
  local expected_sbatch_name="$1"
  shift
  local expected_script="$1"
  shift
  local expected_script_args_name="$1"
  shift
  local expected_flake="$1"
  shift

  split_sbatch_args "$@"
  assert_arrays "$label (sbatch)" "$expected_sbatch_name" SBATCH_ARGS
  if [ "$SCRIPT" != "$expected_script" ]; then
    echo "FAIL: $label (script)"
    echo "expected: $expected_script"
    echo "actual:   $SCRIPT"
    exit 1
  fi
  assert_arrays "$label (script args)" "$expected_script_args_name" SCRIPT_ARGS
  if [ "$FLAKE" != "$expected_flake" ]; then
    echo "FAIL: $label (flake)"
    echo "expected: $expected_flake"
    echo "actual:   $FLAKE"
    exit 1
  fi
}

expected_sbatch=(--nodes=2 --time=10:00)
expected_script_args=()
run_case "basic" expected_sbatch "job.sbatch" expected_script_args "" \
  --nodes=2 --time=10:00 job.sbatch

expected_sbatch=(--nodes 2 --time 10:00)
expected_script_args=(foo bar)
run_case "separate values and script args" expected_sbatch "job.sbatch" expected_script_args "" \
  --nodes 2 --time 10:00 job.sbatch foo bar

expected_sbatch=(--nodes=2)
expected_script_args=()
run_case "explicit flake separate" expected_sbatch "job.sbatch" expected_script_args "/tmp/flake" \
  --nodes=2 --flake /tmp/flake job.sbatch

expected_sbatch=(--nodes=2)
expected_script_args=(foo)
run_case "explicit flake inline" expected_sbatch "job.sbatch" expected_script_args "/tmp/flake" \
  --nodes=2 --flake=/tmp/flake job.sbatch foo

tmpdir="$(mktemp -d)"
trap 'rm -rf "$tmpdir"' EXIT
printf '#!/usr/bin/env bash\n' > "$tmpdir/bash-script"
printf '#!/usr/bin/env python3 -u\n' > "$tmpdir/python-script"

detect_script_runner "$tmpdir/bash-script"
expected_runner=(/usr/bin/env bash)
assert_arrays "bash shebang" expected_runner SCRIPT_RUNNER

detect_script_runner "$tmpdir/python-script"
expected_runner=(/usr/bin/env python3 -u)
assert_arrays "python shebang" expected_runner SCRIPT_RUNNER

echo "All sbatch wrapper tests passed."
