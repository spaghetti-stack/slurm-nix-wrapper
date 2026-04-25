# Slurm Nix wrapper

![Nix](https://nixos.org/) wrapper for ![Slurm](https://slurm.schedmd.com/overview.html) to enable transparent integration of dev envs and Slurm commands like `srun` `salloc` and `sbatch`.

The goal is to make it easier to use Slurm commands on an HPC cluster running NixOS. For example:

```sh
nix develop
srun -N 2 -n 4 <mpi_command>
```

Which will transparently activate the same environment on the allocated compute nodes.
