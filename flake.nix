{
  description = "Slurm wrappers for transparent nix develop in HPC jobs";

  outputs = { self }: {
    lib.mkSlurmWrappers = { pkgs }:
      let
        real_srun   = "/run/current-system/sw/bin/srun";
        real_salloc = "/run/current-system/sw/bin/salloc";
        real_sbatch = "/run/current-system/sw/bin/sbatch";

        # Inside a job: wraps each srun task in nix develop so remote nodes
        # fetch required packages from the binary cache on demand.
        # Outside a job: passes through to real srun (use salloc first).
        srun = pkgs.writeShellScriptBin "srun" ''
          if [ -n "$SLURM_NODELIST" ] && [ -n "$SLURM_NIX_FLAKE" ]; then
            exec ${real_srun} nix develop "$SLURM_NIX_FLAKE" -c "$@"
          else
            exec ${real_srun} "$@"
          fi
        '';

        # salloc passes through — SLURM_NIX_FLAKE from the nix develop shell
        # is inherited by the allocation, so srun calls inside will pick it up.
        salloc = pkgs.writeShellScriptBin "salloc" ''
          exec ${real_salloc} "$@"
        '';

        # Wraps sbatch to auto-detect the nix flake and run the job inside
        # nix develop. Exports SLURM_NIX_FLAKE so srun calls inside the job
        # can wrap remote tasks in nix develop automatically.
        # The submitted script needs no nix boilerplate.
        sbatch = pkgs.writeShellScriptBin "sbatch" ''
          ORIG_ARGS=("$@")
          FLAKE=""
          SCRIPT=""
          PASSTHROUGH=()

          while [ $# -gt 0 ]; do
            case "$1" in
              --flake)   FLAKE="$2"; shift 2 ;;
              --flake=*) FLAKE="''${1#--flake=}"; shift ;;
              *)
                if [ -z "$SCRIPT" ] && [ -f "$1" ]; then
                  SCRIPT="$1"
                else
                  PASSTHROUGH+=("$1")
                fi
                shift ;;
            esac
          done

          if [ -z "$FLAKE" ] && [ -f "$(pwd)/flake.nix" ]; then
            FLAKE="$(pwd)"
          fi

          if [ -z "$SCRIPT" ] || [ -z "$FLAKE" ]; then
            exec ${real_sbatch} "''${ORIG_ARGS[@]}"
          fi

          FLAKE_ABS=$(realpath "$FLAKE")
          SCRIPT_ABS=$(realpath "$SCRIPT")
          WRAPPER=$(mktemp --suffix=.sh)

          {
            printf '%s\n' '#!/usr/bin/env bash'
            grep '^#SBATCH' "$SCRIPT_ABS" 2>/dev/null || true
            printf '\n'
            printf "export SLURM_NIX_FLAKE='%s'\n" "$FLAKE_ABS"
            printf "exec nix develop '%s' -c bash '%s'\n" "$FLAKE_ABS" "$SCRIPT_ABS"
          } > "$WRAPPER"
          chmod +x "$WRAPPER"

          ${real_sbatch} "''${PASSTHROUGH[@]}" "$WRAPPER"
          EXIT=$?
          rm -f "$WRAPPER"
          exit $EXIT
        '';

      in {
        inherit srun salloc sbatch;
      };
  };
}
