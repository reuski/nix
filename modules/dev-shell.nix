{
  perSystem =
    { pkgs, ... }:
    {
      formatter = pkgs.nixfmt-tree;

      devShells.default = pkgs.mkShellNoCC {
        packages = with pkgs; [
          nixd
          nixfmt
          (python3.withPackages (ps: [ ps.pyyaml ]))
        ];
      };
    };
}
