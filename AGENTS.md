# Flake maintenance

- Put user config in `modules/home-manager/`, system config in `modules/{nixos,darwin}/`, and shared compositions in `modules/stacks/`. Import private `modules/hosts/<host>/_*.nix` only from that host.
- Capture `inputs` in the outer flake-parts module; reuse them in the system or Home Manager module. No `specialArgs` or `extraSpecialArgs`.
- Prefer upstream options to custom modules or packages. For new options, use `lib.mkEnableOption` or a typed `lib.mkOption`.
- Keep `nixpkgs` on `nixos-unstable`. Leave routine lock refreshes to CI; include `flake.lock` with input-graph changes. Don’t bump `stateVersion` with inputs.
- Keep plaintext and private keys out of Git **and the Nix store**. Use sops-nix secret paths or `sops.templates` at runtime.
- Track new flake source files before evaluating. Run [Validate](README.md#validate); build affected host checks on the matching platform.
