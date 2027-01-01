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
        version = "0-unstable-2026-12-31";
        src = fetchFromGitHub {
          owner = "reuski";
          repo = "reuski.dev";
          rev = "c6f7fb22805c61e55f3aefbef12fd2701c9465fd";
          hash = "sha256-KEwZSQbH0Wq/mMtyzIuEKPKEohTTwCDf4etDcFhZ/iE=";
        };
        npmDepsHash = "sha256-3BbNE7bcF1ucZtLgcidVka4OMlPly5764jEFDuvD2xg=";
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
        version = "0-unstable-2027-01-01";
        src = fetchFromGitHub {
          owner = "reuski";
          repo = "wahuu.games";
          rev = "0f26ba92a23ea65848788f6d07741553a79b2a78";
          hash = "sha256-sus4XD6VRdaagvlfyw04ejtIHSESq0UsrNFQagpZQIo=";
        };
        npmDepsHash = "sha256-vEbtc/LroAaAB5Y4SMm9/DGp5wWPTHO6//71ElBnVjs=";
        entryPoint = "src/server/index.ts";
      };
    };
}
