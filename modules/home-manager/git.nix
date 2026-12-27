{
  flake.modules.homeManager.git =
    { osConfig, ... }:
    {
      programs.gh.enable = true;
      programs.delta = {
        enable = true;
        enableGitIntegration = true;
        options = {
          navigate = true;
          side-by-side = true;
          syntax-theme = "gruvbox-dark";
        };
      };

      programs.git = {
        enable = true;
        ignores = [
          "AGENTS.md"
          ".DS_Store"
          ".AppleDouble"
          ".LSOverride"
          "._*"
          ".Spotlight-V100"
          ".TemporaryItems"
          ".Trashes"
          ".fseventsd"
          ".localized"
          "__MACOSX/"
          ".directory"
          ".Trash-*"
          ".fuse_hidden*"
          ".nfs*"
          "nohup.out"
          "*~"
          "[._]*.s[a-v][a-z]"
          "[._]*.sw[a-p]"
          "[._]*.un~"
          "Session.vim"
          "Sessionx.vim"
          ".netrwhist"
          ".direnv/"
          ".devenv/"
          ".env"
          ".env.local"
          ".env.*.local"
        ];
        settings = {
          user.name = osConfig.profile.fullName;
          user.email = osConfig.profile.email;
          init.defaultBranch = "main";
          pull.rebase = true;
          push.autoSetupRemote = true;
          fetch.prune = true;
          rebase.autoStash = true;
          diff.algorithm = "histogram";
          merge.conflictStyle = "zdiff3";
        };
      };
    };
}
