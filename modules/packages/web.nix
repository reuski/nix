{
  inputs,
  lib,
  ...
}:
{
  flake.overlays.web =
    final: _prev:
    let
      inherit (final) fetchFromGitHub makeWrapper playwright-driver;
      nodejs = if lib.hasInfix "-" final.nodejs_latest.version then final.nodejs else final.nodejs_latest;
      buildNpmPackage = final.buildNpmPackage.override { inherit nodejs; };

      nodeService =
        {
          pname,
          entryPoint ? "build/index.js",
          ...
        }@args:
        buildNpmPackage (
          removeAttrs args [ "entryPoint" ]
          // {
            nativeBuildInputs = [ makeWrapper ];
            postInstall = ''
              mv $out/lib/node_modules/${pname} $out/app
              test -f $out/app/${entryPoint}
              makeWrapper ${lib.getExe nodejs} $out/bin/web-${pname} \
                --add-flags "$out/app/${entryPoint}"
            '';
          }
        );

      playwrightFirefox = playwright-driver.selectBrowsers {
        withChromium = false;
        withWebkit = false;
        withFfmpeg = false;
        withChromiumHeadlessShell = false;
      };
    in
    {
      web-reuski-dev = buildNpmPackage {
        pname = "reuski-dev";
        version = "0-unstable-2027-01-02";
        src = fetchFromGitHub {
          owner = "reuski";
          repo = "reuski.dev";
          rev = "843149d1c7135ef27a9db54193db825cbaed44cf";
          hash = "sha256-f77srqItHCKwYE5a6YcbOmT002icDA2OkH9TkHpkf00=";
        };
        npmDepsHash = "sha256-zLXgB4AFJskD4HBxt0bDKdZKK4oD0A/Kgl7vUw+CtxE=";
        installPhase = ''
          runHook preInstall
          cp -r _site $out
          runHook postInstall
        '';
      };

      web-beebud = nodeService {
        pname = "beebud";
        version = "0-unstable-2027-01-01";
        src = fetchFromGitHub {
          owner = "reuski";
          repo = "beebud";
          rev = "e09264b45233835da0f84a01de61eb138f5e2f02";
          hash = "sha256-kgOqK0ghRXLK3un4xsOUEuZc0VRmOXxOasxsN/aSiL8=";
        };
        npmDepsHash = "sha256-3h3SF5aDJQPxjRUlUUBpireSo7MRrjw566bMUVgXbbE=";
      };

      web-juttu = nodeService {
        pname = "juttu";
        version = "0-unstable-${inputs.juttu.shortRev or "unknown"}";
        src = inputs.juttu.outPath;
        npmDepsHash = "sha256-WLQwd34kP/5O+Ztt4mRaCFDYYQWnhUwM0Cw0PZHRIkM=";
      };

      web-hevi-live = buildNpmPackage {
        pname = "hevi-live";
        version = "0-unstable-${inputs.hevi-live.shortRev or "unknown"}";
        src = inputs.hevi-live.outPath;
        npmDepsHash = "sha256-z688+s2IL8YJgkU9D+PJh13Fwgs1fcLPRA33W9+kqjU=";
        nativeBuildInputs = [ makeWrapper ];
        installPhase = ''
          runHook preInstall
          mkdir -p $out/node_modules
          cp -r dist package.json $out/
          cp -r node_modules/htmlrewriter $out/node_modules/
          ln -s ${playwright-driver} $out/node_modules/playwright-core
          makeWrapper ${lib.getExe nodejs} $out/bin/web-hevi-live \
            --add-flags "$out/dist/web.js"
          makeWrapper ${lib.getExe nodejs} $out/bin/sync-hevi-live \
            --set PLAYWRIGHT_BROWSERS_PATH ${playwrightFirefox} \
            --add-flags "$out/dist/sync.js"
          runHook postInstall
        '';
      };

      web-wahuu-games = nodeService {
        pname = "wahuu-games";
        version = "0-unstable-2027-01-02";
        src = fetchFromGitHub {
          owner = "reuski";
          repo = "wahuu.games";
          rev = "89f3e9462c55c0255176d39b2837bf61851fd8fd";
          hash = "sha256-fW1Y8gOqzzuAQspXsX6wSkFV7fkC067gqguqC/PeEqM=";
        };
        npmDepsHash = "sha256-vEbtc/LroAaAB5Y4SMm9/DGp5wWPTHO6//71ElBnVjs=";
        entryPoint = "src/server/index.ts";
      };
    };
}
