# Slurm Nix wrapper

Transparent `nix develop` integration for Slurm HPC clusters running NixOS.

## How it works

1. User runs `nix develop` on the login node — this sets `SLURM_NIX_FLAKE`,
   `PATH`, and other dev-shell variables in the environment.

2. User submits jobs with **unmodified** `srun`, `salloc`, or `sbatch`.
   Slurm passes the environment (including the dev-shell `PATH`) to the job.

3. A small **Prolog script** runs on each compute node before the job starts.
   It calls `nix develop <flake> -c true` to populate `/nix/store` with the
   required paths.  Nix skips paths that are already present.

The task then runs with the correct `PATH` — the store paths are now local,
so all binaries and libraries resolve.

## Deployment

```nix
# flake.nix
{
  inputs.slurm-nix-wrapper.url = "...";

  # In your NixOS configuration:
  imports = [ slurm-nix-wrapper.nixosModules.default ];
  services.slurm-nix-wrapper.enable = true;
}
```

Then add to your `slurm.conf`:

```
Prolog=/etc/slurm/nix-prolog.sh
PrologFlags=Alloc
```

Requires Slurm ≥ 20.11 (`PrologFlags=Alloc`).
