{
  description = "Slurm wrappers for transparent nix develop in HPC jobs";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-25.11";

  outputs = { self, nixpkgs }: {
    lib.mkSlurmWrappers = { pkgs }:
      let
        real_srun   = "/run/current-system/sw/bin/srun";
        real_salloc = "/run/current-system/sw/bin/salloc";
        real_sbatch = "/run/current-system/sw/bin/sbatch";
        srunWrapperLib = builtins.readFile ./srun-wrapper-lib.sh;
        sbatchWrapperLib = builtins.readFile ./sbatch-wrapper-lib.sh;

        # Outside a job: insert nix develop before the user command so
        # real_srun handles allocation. Each node fetches packages on demand.
        srun = pkgs.writeShellScriptBin "srun" ''
          ${srunWrapperLib}
          split_srun_args "$@"

          if [ -z "$SLURM_NIX_FLAKE" ]; then
            if [ -f "$(pwd)/flake.nix" ]; then
              export SLURM_NIX_FLAKE="$(pwd)"
            else
              exec ${real_srun} "$@"
            fi
          fi

          if [ "''${#CMD_ARGS[@]}" -eq 0 ]; then
            exec ${real_srun} "''${SRUN_ARGS[@]}"
          fi

          echo "Copying nix closure to allocated nodes..."
          ${real_srun} "''${SRUN_ARGS[@]}" bash -c '${srunWrapperLib}
          warmup_node'
          echo "Done."
          exec ${real_srun} "''${SRUN_ARGS[@]}" "''${CMD_ARGS[@]}"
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
          ${sbatchWrapperLib}
          split_sbatch_args "$@"

          if [ -z "$FLAKE" ] && [ -f "$(pwd)/flake.nix" ]; then
            FLAKE="$(pwd)"
          fi

          if [ -z "$SCRIPT" ] || [ -z "$FLAKE" ] || [ ! -f "$SCRIPT" ]; then
            exec ${real_sbatch} "''${ORIG_ARGS[@]}"
          fi

          FLAKE_ABS=$(realpath "$FLAKE")
          SCRIPT_ABS=$(realpath "$SCRIPT")
          detect_script_runner "$SCRIPT_ABS"
          WRAPPER=$(mktemp --suffix=.sh)

          {
            printf '%s\n' '#!/usr/bin/env bash'
            grep '^#SBATCH' "$SCRIPT_ABS" 2>/dev/null || true
            printf '\n'
            printf "export SLURM_NIX_FLAKE='%s'\n" "$FLAKE_ABS"
            printf 'exec nix develop %q -c' "$FLAKE_ABS"
            for arg in "''${SCRIPT_RUNNER[@]}"; do
              printf ' %q' "$arg"
            done
            printf ' %q' "$SCRIPT_ABS"
            for arg in "''${SCRIPT_ARGS[@]}"; do
              printf ' %q' "$arg"
            done
            printf '\n'
          } > "$WRAPPER"
          chmod +x "$WRAPPER"

          ${real_sbatch} "''${SBATCH_ARGS[@]}" "$WRAPPER"
          EXIT=$?
          rm -f "$WRAPPER"
          exit $EXIT
        '';

      in {
        inherit srun salloc sbatch;
      };
    checks.x86_64-linux.srun-wrapper-tests =
      let
        pkgs = import nixpkgs { system = "x86_64-linux"; };
      in
      pkgs.runCommand "srun-wrapper-tests" { } ''
        ${pkgs.bash}/bin/bash ${./tests/srun-wrapper-tests.sh}
        touch $out
      '';
    checks.x86_64-linux.sbatch-wrapper-tests =
      let
        pkgs = import nixpkgs { system = "x86_64-linux"; };
      in
      pkgs.runCommand "sbatch-wrapper-tests" { } ''
        ${pkgs.bash}/bin/bash ${./tests/sbatch-wrapper-tests.sh}
        touch $out
      '';
  };
}
