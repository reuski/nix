# Flake maintenance

- Put user config in `modules/home-manager/`, system config in `modules/{nixos,darwin}/`, and shared roles in `modules/stacks/`. Import `modules/hosts/<host>/_*.nix` only from that host.
- Capture `inputs` in the outer flake-parts module. No `specialArgs` or `extraSpecialArgs`.
- Prefer upstream options, packages and builders. Use `lib.mkEnableOption` or a typed `lib.mkOption` for new options.
- Keep `nixos-unstable`. Daily CI updates inputs and package hashes. Include `flake.lock` with input-graph changes; leave `stateVersion` alone during updates.
- Keep Pi on npm `@latest` and llama.cpp on upstream `HEAD` at invocation.
- Keep plaintext secrets and private keys out of Git and the Nix store. Use sops-nix paths or templates at runtime. Preserve admin access from all three workstations.
- Track new flake sources before evaluation. Run [Validate](README.md#validate) and build affected host checks on matching platforms.
