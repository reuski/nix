{ ... }:
{
  flake.modules.darwin.apps =
    { ... }:
    {
      homebrew.casks = [
        "zed"
        "helium-browser"
        "firefox@developer-edition"
        "macshot"
        "tablepro"
      ];
    };
}
