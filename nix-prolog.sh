#!/bin/sh
set -eu

# TaskProlog receives the user's full environment (PATH includes nix store
# entries from `nix develop`).  Overwrite PATH for the script's own needs,
# then scan the original for missing store paths.
_JOB_PATH="${PATH:-}"

PATH="/run/current-system/sw/bin:/nix/var/nix/profiles/default/bin"
export PATH

_path_entries=$(echo "${_JOB_PATH}" | tr ':' '\n' | grep '^/nix/store/' | sort -u || true)
[ -n "$_path_entries" ] || exit 0

_node=$(hostname 2>/dev/null || head -1 /proc/sys/kernel/hostname 2>/dev/null || echo node)

echo "slurm-nix: [job ${SLURM_JOB_ID:-?}] $_node warmup start" >&2

echo "$_path_entries" | while IFS= read -r _entry; do
  _top=$(echo "$_entry" | sed -n 's|^\(/nix/store/[^/]*\).*|\1|p')
  [ -n "$_top" ] || continue
  [ -e "$_top" ] && continue
  echo "slurm-nix: [job ${SLURM_JOB_ID:-?}] $_node fetching $_top" >&2
  nix-store --realise "$_top" >/dev/null 2>&1 || true
done

echo "slurm-nix: [job ${SLURM_JOB_ID:-?}] $_node warmup done" >&2
exit 0
