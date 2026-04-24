sbatch_option_takes_value_long() {
  case "$1" in
    --account|--acctg-freq|--array|--batch|--bb|--bbf|--begin|--chdir|--cluster-constraint|--clusters|--comment|--constraint|--container|--container-id|--container-mounts|--container-workdir|--cpus-per-gpu|--cpus-per-task|--deadline|--delay-boot|--distribution|--error|--exclude|--export|--gpus|--gpus-per-node|--gpus-per-socket|--gpus-per-task|--gres|--gres-flags|--hint|--input|--job-name|--licenses|--mail-type|--mail-user|--mcs-label|--mem|--mem-bind|--mem-per-cpu|--mem-per-gpu|--nodelist|--nodes|--ntasks|--ntasks-per-core|--ntasks-per-gpu|--ntasks-per-node|--ntasks-per-socket|--open-mode|--output|--oversubscribe|--parsable|--partition|--priority|--profile|--qos|--reservation|--signal|--spread-job|--switches|--thread-spec|--threads-per-core|--time|--tmp|--uid|--wckey|--wrap)
      return 0
      ;;
    *)
      return 1
      ;;
  esac
}

sbatch_option_takes_value_short() {
  case "$1" in
    -A|-a|-b|-c|-C|-D|-e|-F|-G|-H|-i|-J|-L|-M|-m|-N|-n|-o|-O|-p|-q|-s|-t|-u|-w|-W|-x)
      return 0
      ;;
    *)
      return 1
      ;;
  esac
}

split_sbatch_args() {
  SBATCH_ARGS=()
  SCRIPT_ARGS=()
  SCRIPT=""
  FLAKE=""

  local parsing_options=1
  local expect_value=0
  local arg

  for arg in "$@"; do
    if [ "$expect_value" -eq 2 ]; then
      FLAKE="$arg"
      expect_value=0
      continue
    fi

    if [ "$parsing_options" -eq 1 ]; then
      if [ "$expect_value" -eq 1 ]; then
        SBATCH_ARGS+=("$arg")
        expect_value=0
        continue
      fi

      case "$arg" in
        --)
          parsing_options=0
          ;;
        --flake)
          expect_value=2
          ;;
        --flake=*)
          FLAKE="${arg#--flake=}"
          ;;
        --*=*)
          SBATCH_ARGS+=("$arg")
          ;;
        --*)
          SBATCH_ARGS+=("$arg")
          if sbatch_option_takes_value_long "$arg"; then
            expect_value=1
          fi
          ;;
        -?)
          SBATCH_ARGS+=("$arg")
          if sbatch_option_takes_value_short "$arg"; then
            expect_value=1
          fi
          ;;
        -?*)
          SBATCH_ARGS+=("$arg")
          ;;
        *)
          parsing_options=0
          SCRIPT="$arg"
          ;;
      esac
    elif [ -z "$SCRIPT" ]; then
      SCRIPT="$arg"
    else
      SCRIPT_ARGS+=("$arg")
    fi
  done
}

detect_script_runner() {
  local script="$1"
  local first_line

  IFS= read -r first_line < "$script" || true
  if [ "${first_line#\#!}" != "$first_line" ]; then
    first_line="${first_line#\#!}"
    read -r -a SCRIPT_RUNNER <<< "$first_line"
  else
    SCRIPT_RUNNER=(bash)
  fi
}
