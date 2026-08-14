{
  description = "Transparent nix store warming for Slurm HPC jobs";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-25.11";

  outputs = { self, nixpkgs }:
    let
      supportedSystems = [ "x86_64-linux" "aarch64-linux" ];
      forAllSystems = f: nixpkgs.lib.genAttrs supportedSystems
        (system: f (import nixpkgs { inherit system; }));
    in
    {
      packages = forAllSystems (pkgs: {
        nixProlog = pkgs.runCommand "slurm-nix-prolog" { } ''
          install -Dm555 ${./nix-prolog.sh} $out/bin/nix-prolog
        '';
      });

      nixosModules.default = { config, lib, pkgs, ... }:
        let
          cfg = config.services.slurm-nix-wrapper;
          hasTaskProlog = lib.any (
            line: builtins.match "[[:space:]]*TaskProlog[[:space:]]*=.*" line != null
          ) (lib.splitString "\n" config.services.slurm.extraConfig);
        in
        {
          options.services.slurm-nix-wrapper = with lib; {
            enable = mkEnableOption "nix store warming in Slurm Prolog";

            prologPath = mkOption {
              type = types.str;
              default = "/etc/slurm/nix-prolog.sh";
              description = "Path to the nix-prolog script on compute nodes.";
            };
          };

          config = lib.mkIf cfg.enable {
            environment.etc."slurm/nix-prolog.sh" = {
              source = "${self.packages.${pkgs.system}.nixProlog}/bin/nix-prolog";
              mode = "0555";
            };

            warnings = lib.optional (!hasTaskProlog) ''
              slurm-nix-wrapper: add the following to your slurm.conf:

                TaskProlog=${cfg.prologPath}
            '';
          };
        };

      checks = forAllSystems (pkgs: {
        nix-prolog = pkgs.runCommand "slurm-nix-prolog-test" { } ''
          set -euo pipefail
          prolog="${self.packages.${pkgs.system}.nixProlog}/bin/nix-prolog"

          # 1. No PATH set —> exits 0
          PATH="" ${pkgs.bash}/bin/bash "$prolog" && echo "PASS: empty PATH" || { echo "FAIL: empty PATH"; exit 1; }

          # 2. PATH with no nix store entries —> exits 0
          PATH="/usr/bin:/usr/local/bin" ${pkgs.bash}/bin/bash "$prolog" && echo "PASS: no nix paths" || { echo "FAIL: no nix paths"; exit 1; }

          # 3. PATH with nix store entries —> should not crash (nix-store
          #    might not be available in sandbox, but script handles it)
          PATH="/nix/store/ffffffffffffffffffffffffffffffff-fake-1.0/bin:/usr/bin" \
            ${pkgs.bash}/bin/bash "$prolog" 2>/dev/null && echo "PASS: nix paths handled" || { echo "FAIL: nix paths crash"; exit 1; }

          touch $out
        '';
      });
    };
}
