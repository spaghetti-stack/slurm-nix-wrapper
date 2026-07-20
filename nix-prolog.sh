#!/bin/sh
set -eu

_JOB_PATH="${PATH:-}"

PATH="/run/current-system/sw/bin:/nix/var/nix/profiles/default/bin"
export PATH

_path_entries=$(echo "${_JOB_PATH}" | tr ':' '\n' | grep '^/nix/store/' | sort -u || true)
[ -n "$_path_entries" ] || exit 0

_node=$(hostname 2>/dev/null || head -1 /proc/sys/kernel/hostname 2>/dev/null || echo node)
_jid=${SLURM_JOB_ID:-?}

echo "print slurm-nix: [job $_jid] $_node warming (nix-store --realise)" >&1

echo "$_path_entries" | while IFS= read -r _entry; do
  _top=$(echo "$_entry" | sed -n 's|^\(/nix/store/[^/]*\).*|\1|p')
  [ -n "$_top" ] || continue
  [ -e "$_top" ] && continue
  echo "print slurm-nix: [job $_jid] $_node fetching $_top" >&1
  nix-store --realise "$_top" >/dev/null 2>&1 || true
done

echo "print slurm-nix: [job $_jid] $_node ready" >&1
exit 0
