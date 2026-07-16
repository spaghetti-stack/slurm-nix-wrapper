srun_option_takes_value_long() {
  case "$1" in
    --account|--acctg-freq|--bb|--bbf|--bcast|--burst-buffer|--chdir|--clusters|--comment|--constraint|--container|--container-id|--cpu-bind|--cpus-per-gpu|--cpus-per-task|--distribution|--error|--exclude|--export|--gpus|--gpus-per-node|--gpus-per-socket|--gpus-per-task|--gres|--gres-flags|--hint|--input|--job-name|--kill-on-bad-exit|--licenses|--mail-type|--mcs-label|--mem|--mem-bind|--mem-per-cpu|--mem-per-gpu|--network|--nice|--nodelist|--nodes|--ntasks|--ntasks-per-core|--ntasks-per-gpu|--ntasks-per-node|--ntasks-per-socket|--open-mode|--output|--partition|--power|--priority|--profile|--qos|--relative|--reservation|--signal|--slurmd-debug|--sockets-per-node|--spread-job|--switches|--task-prolog|--task-epilog|--tasks-per-node|--thread-spec|--threads-per-core|--time|--tmp|--wckey|--wrap)
      return 0
      ;;
    *)
      return 1
      ;;
  esac
}

srun_option_takes_value_short() {
  case "$1" in
    -A|-B|-b|-c|-C|-D|-e|-E|-G|-g|-i|-J|-K|-L|-m|-M|-N|-n|-o|-O|-p|-Q|-s|-t|-u|-w|-W|-x)
      return 0
      ;;
    *)
      return 1
      ;;
  esac
}

split_srun_args() {
  SRUN_ARGS=()
  CMD_ARGS=()

  local parsing_srun_args=1
  local expect_value=0
  local arg

  for arg in "$@"; do
    if [ "$parsing_srun_args" -eq 1 ]; then
      if [ "$expect_value" -eq 1 ]; then
        SRUN_ARGS+=("$arg")
        expect_value=0
        continue
      fi

      case "$arg" in
        --)
          parsing_srun_args=0
          ;;
        --*=*)
          SRUN_ARGS+=("$arg")
          ;;
        --*)
          SRUN_ARGS+=("$arg")
          if srun_option_takes_value_long "$arg"; then
            expect_value=1
          fi
          ;;
        -?)
          SRUN_ARGS+=("$arg")
          if srun_option_takes_value_short "$arg"; then
            expect_value=1
          fi
          ;;
        -?*)
          SRUN_ARGS+=("$arg")
          ;;
        *)
          parsing_srun_args=0
          CMD_ARGS+=("$arg")
          ;;
      esac
    else
      CMD_ARGS+=("$arg")
    fi
  done
}

warmup_node() {
  export XDG_CACHE_HOME="${TMPDIR:-/tmp}"
  echo "  -> $(hostname)"
  local n
  n=$(nix develop "$SLURM_NIX_FLAKE" -c true 2>&1 >/dev/null | grep -c "^copying" || true)
  echo "  <- $(hostname) done ($n paths)"
}
