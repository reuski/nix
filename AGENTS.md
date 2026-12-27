# Flake maintenance

- Put user config in `modules/home-manager/`, system config in `modules/{nixos,darwin}/`, and shared roles in `modules/stacks/`. Import `modules/hosts/<host>/_*.nix` only from that host.
- Capture `inputs` in the outer flake-parts module. Use Home Manager’s `osConfig` for system settings. No `specialArgs` or `extraSpecialArgs`.
- Prefer upstream options, packages and builders. Let imports select roles. Add a typed `lib.mkOption` or `lib.mkEnableOption` only for an independent choice.
- Keep `nixos-unstable`. Daily CI updates inputs and package hashes. Include `flake.lock` with input-graph changes. Leave `stateVersion` alone during updates.
- Keep Pi on npm `@latest` and llama.cpp on upstream `HEAD` at invocation.
- Keep plaintext secrets and private keys out of Git and the Nix store. Use sops-nix paths or templates at runtime. Keep credentials out of process arguments. Preserve admin access from all three workstations.
- Track new flake sources before evaluation. Run [Validate](README.md#validate) and build affected host checks on matching platforms.
- Omit comments and Unicode dot separators. Keep README.md to commands and short operational notes.
