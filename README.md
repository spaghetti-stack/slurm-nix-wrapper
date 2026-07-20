# Slurm Nix wrapper

Transparent `nix develop` integration for Slurm HPC clusters running NixOS.

## How it works

1. User runs `nix develop` on the login node — this sets `PATH` to include
   `/nix/store/<hash>-pkg/bin` entries.

2. User submits jobs with **unmodified** `srun`, `salloc`, or `sbatch`.
   Slurm passes the environment (including the dev-shell `PATH`) to the job.

3. A small **TaskProlog** script runs on each compute node before each task.
   It scans `PATH` for `/nix/store/...` entries and calls
   `nix-store --realise` on any that are missing, pulling them from the
   configured substituters (typically the head node).

4. The task runs with the correct `PATH` — store paths are now local.

## Deployment

```nix
# flake.nix
{
  inputs.slurm-nix-wrapper.url = "...";

  imports = [ slurm-nix-wrapper.nixosModules.default ];
  services.slurm-nix-wrapper.enable = true;
}
```

Add to your `slurm.conf`:

```
TaskProlog=/etc/slurm/nix-prolog.sh
```

No other changes needed.  Users just `nix develop` before `srun` / `salloc` / `sbatch`.
