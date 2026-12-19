{ ... }:
{
  flake.modules.homeManager.pi =
    {
      lib,
      pkgs,
      ...
    }:
    let
      webPython = pkgs.python3.withPackages (ps: [ ps.trafilatura ]);
      webSource = lib.fileset.toSource {
        root = ./pi/web;
        fileset = lib.fileset.unions [
          ./pi/web/core.ts
          ./pi/web/extension.ts
          ./pi/web/extract.py
        ];
      };
      webBootstrap = pkgs.replaceVars ./pi/web/bootstrap.ts {
        inherit webSource;
        python = lib.getExe' webPython "python3";
      };
      delegateSource = lib.fileset.toSource {
        root = ./pi/delegate;
        fileset = lib.fileset.unions [
          ./pi/delegate/index.ts
          ./pi/delegate/lifecycle.ts
          ./pi/delegate/scripts/handback.ts
        ];
      };
      timeout = lib.getExe' pkgs.coreutils "timeout";
      delegateBootstrap = pkgs.replaceVars ./pi/delegate/bootstrap.ts {
        inherit delegateSource timeout;
        runner = pkgs.replaceVars ./pi/delegate/scripts/run.sh {
          inherit timeout;
          handback = "${delegateSource}/scripts/handback.ts";
        };
      };
    in
    {
      config = {
        home.packages = [ pkgs.pi-coding-agent ];

        home.file.".pi/agent/themes/gruvbox.json".source = ./pi/gruvbox.json;

        home.file.".pi/agent/AGENTS.md".source = ./pi/rules.md;

        home.file.".pi/agent/extensions/delegate/index.ts".source = delegateBootstrap;

        home.file.".pi/agent/skills/prioritize/SKILL.md".source = ./pi/prioritize/SKILL.md;

        home.file.".pi/agent/skills/prioritize/references/github.md".source =
          ./pi/prioritize/references/github.md;

        home.file.".pi/agent/skills/review/SKILL.md".source = ./pi/review/SKILL.md;

        home.file.".pi/agent/skills/resolve/SKILL.md".source = ./pi/resolve/SKILL.md;

        home.file.".pi/agent/skills/simplify/SKILL.md".source = ./pi/simplify/SKILL.md;

        home.file.".pi/agent/extensions/web/index.ts".source = webBootstrap;

        home.file.".pi/agent/extensions/compact/index.ts".source = ./pi/compact/index.ts;

        home.file.".pi/agent/extensions/statusline/index.ts".source = ./pi/statusline/index.ts;

        home.file.".pi/agent/settings.json".source = ./pi/settings.json;
      };
    };
}
