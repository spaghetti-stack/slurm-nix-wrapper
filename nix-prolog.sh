#!/bin/sh
set -eu

# TaskProlog receives the user's full environment.  Save the job's PATH
# (which has nix store entries from `nix develop`) before overwriting it
# with a system PATH so the script itself can find basic utilities.
_JOB_PATH="${PATH:-}"

PATH="/run/current-system/sw/bin:/nix/var/nix/profiles/default/bin"
export PATH

_node=$(hostname 2>/dev/null || head -1 /proc/sys/kernel/hostname 2>/dev/null || echo node)
_jobid="${SLURM_JOB_ID:-?}"

_path_entries=$(echo "${_JOB_PATH}" | tr ':' '\n' | grep '^/nix/store/' | sort -u || true)
[ -n "$_path_entries" ] || exit 0

echo "slurm-nix: [job $_jobid] $_node warmup start" >&2

echo "$_path_entries" | while IFS= read -r _entry; do
  _top=$(echo "$_entry" | sed -n 's|^\(/nix/store/[^/]*\).*|\1|p')
  [ -n "$_top" ] || continue
  if [ -e "$_top" ]; then
    :
  else
    echo "slurm-nix: [job $_jobid] $_node fetching $_top" >&2
    nix-store --realise "$_top" >/dev/null 2>&1 || true
  fi
done

echo "slurm-nix: [job $_jobid] $_node warmup done" >&2
exit 0
