#!/bin/sh
# nix-prolog.sh — Slurm Prolog for compute nodes.
#
# Inspects the job's PATH for /nix/store entries and ensures those store
# paths exist on the local node.  No flake variable needed — any
# nix-managed environment warms up automatically.
#
# Deployment (slurm.conf):
#   Prolog=/etc/slurm/nix-prolog.sh
#   PrologFlags=Alloc

set -eu

# slurmd runs with a minimal PATH — add system paths we need
PATH="/run/current-system/sw/bin:${PATH:-}"

_node=$(hostname 2>/dev/null || head -1 /proc/sys/kernel/hostname 2>/dev/null || echo node)
_jobid="${SLURM_JOB_ID:-?}"

_path_entries=$(echo "${PATH:-}" | tr ':' '\n' | grep '^/nix/store/' | sort -u || true)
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
