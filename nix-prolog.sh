#!/bin/sh
set -eu

_JOB_PATH="${PATH:-}"

PATH="/run/current-system/sw/bin:/nix/var/nix/profiles/default/bin"
export PATH

_path_entries=$(echo "${_JOB_PATH}" | tr ':' '\n' | grep '^/nix/store/' | sort -u || true)
[ -n "$_path_entries" ] || exit 0

_node=$(hostname 2>/dev/null || head -1 /proc/sys/kernel/hostname 2>/dev/null || echo node)
_jid=${SLURM_JOB_ID:-?}

_tmp="/tmp/slurm-nix-${_jid}-${_node}"
echo "$_path_entries" | while IFS= read -r _entry; do
  _top=$(echo "$_entry" | sed -n 's|^\(/nix/store/[^/]*\).*|\1|p')
  [ -n "$_top" ] || continue
  [ -e "$_top" ] && continue
  echo "$_top"
done > "$_tmp"

_missing=$(wc -l < "$_tmp" || echo 0)

if [ "$_missing" -eq 0 ]; then
  echo "print slurm-nix: [job $_jid] $_node nothing to do"
  rm -f "$_tmp"
  exit 0
fi

echo "print slurm-nix: [job $_jid] $_node warming $_missing paths..."

_start=$(date +%s)
while IFS= read -r _top; do
  nix-store --realise "$_top" >/dev/null 2>&1 || true
done < "$_tmp"
_dur=$(($(date +%s) - _start))

echo "print slurm-nix: [job $_jid] $_node done in ${_dur}s ($_missing paths)"
rm -f "$_tmp"
exit 0
