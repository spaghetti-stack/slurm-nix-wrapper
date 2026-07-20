#!/bin/sh
set -eu

# slurmd passes the job's environment via PrologFlags=Alloc.  The job PATH
# has nix store entries but lacks system utilities.  Save it, then set a
# PATH the script itself can run with.
_JOB_PATH="${PATH:-}"

PATH="/run/current-system/sw/bin:/nix/var/nix/profiles/default/bin"
export PATH

_node=$(hostname 2>/dev/null || head -1 /proc/sys/kernel/hostname 2>/dev/null || echo node)
_jobid="${SLURM_JOB_ID:-?}"

_path_entries=$(echo "${_JOB_PATH}" | tr ':' '\n' | grep '^/nix/store/' | sort -u || true)

env > /tmp/slurm-nix-env
echo "job_path=${_JOB_PATH}" > /tmp/slurm-nix-debug
echo "path_entries=${_path_entries}" >> /tmp/slurm-nix-debug

[ -n "$_path_entries" ] || exit 0
echo "$_JOB_PATH" > /tmp/slurm-nix-job-path
echo "$_path_entries" > /tmp/slurm-nix-path-entries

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
