{ ... }:
{
  flake.modules.darwin.apps =
    { ... }:
    {
      homebrew.casks = [
        "ghostty"
        "rex-app"
        "zed"
        "helium-browser"
        "firefox@developer-edition"
        "macshot"
        "tablepro"
      ];
    };
}
