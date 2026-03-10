{
  description = "Slurm wrappers that auto-copy nix closures to compute nodes";

  outputs = { self }: {
    # Export the wrapper builder function
    lib.mkSlurmWrappers = { pkgs, packages }:
      let
        # Bundle all packages for copying to compute nodes
        closurePaths = pkgs.symlinkJoin {
          name = "slurm-closure-paths";
          paths = packages;
        };

        # Real slurm binaries (avoid calling wrapper recursively)
        real_srun = "/run/current-system/sw/bin/srun";
        real_salloc = "/run/current-system/sw/bin/salloc";
        real_scontrol = "/run/current-system/sw/bin/scontrol";

        # Helper script to copy closure to all allocated nodes
        copy-closure = pkgs.writeShellScript "copy-closure" ''
          if [ -n "$SLURM_NODELIST" ]; then
            echo "Copying nix closure to allocated nodes..."
            for node in $(${real_scontrol} show hostnames "$SLURM_NODELIST"); do
              echo "  -> $node"
              nix copy --to "ssh://$node" "${closurePaths}" 2>/dev/null || true
            done
            echo "Done."
          fi
        '';

        # Wrapper for srun that copies nix closure to allocated nodes first
        srun = pkgs.writeShellScriptBin "srun" ''
          if [ -n "$SLURM_NODELIST" ]; then
            # Already in an allocation - copy and run
            ${copy-closure}
            echo "Running: srun $*"
            exec ${real_srun} "$@"
          else
            # Not in allocation - parse args for salloc (resource args only)
            SALLOC_ARGS=""
            ARGS=("$@")
            i=0
            while [ $i -lt ''${#ARGS[@]} ]; do
              arg="''${ARGS[$i]}"
              case "$arg" in
                -N|--nodes|-n|--ntasks|--ntasks-per-node|-t|--time|-p|--partition|-w|--nodelist)
                  # Space-separated: -N 2
                  SALLOC_ARGS="$SALLOC_ARGS $arg ''${ARGS[$((i+1))]}"
                  i=$((i+2))
                  ;;
                -N=*|--nodes=*|-n=*|--ntasks=*|--ntasks-per-node=*|-t=*|--time=*|-p=*|--partition=*|-w=*|--nodelist=*)
                  # Equals form: -N=2
                  SALLOC_ARGS="$SALLOC_ARGS $arg"
                  i=$((i+1))
                  ;;
                -N[0-9]*|-n[0-9]*|-t[0-9]*|-p[a-zA-Z]*|-w[a-zA-Z]*)
                  # Concatenated form: -N2, -n4, -t60, -ppartition, -wnode
                  SALLOC_ARGS="$SALLOC_ARGS $arg"
                  i=$((i+1))
                  ;;
                *)
                  i=$((i+1))
                  ;;
              esac
            done
            # Store all original args in env var using printf %q for proper escaping
            export __SRUN_ORIG_ARGS=$(printf '%q ' "$@")
            # Allocate, copy closures, then run srun with all original args via eval
            exec ${real_salloc} $SALLOC_ARGS ${pkgs.bash}/bin/bash -c '
              ${copy-closure}
              echo "Running: srun $__SRUN_ORIG_ARGS"
              eval "exec ${real_srun} $__SRUN_ORIG_ARGS"
            '
          fi
        '';

        # Wrapper for salloc that copies closure after allocation, then starts shell
        salloc = pkgs.writeShellScriptBin "salloc" ''
          exec ${real_salloc} "$@" ${pkgs.bash}/bin/bash -c '
            ${copy-closure}
            exec ${pkgs.bash}/bin/bash
          '
        '';

      in {
        inherit srun salloc copy-closure closurePaths;
      };
  };
}
