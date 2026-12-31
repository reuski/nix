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
        version = "0-unstable-2026-12-31";
        src = fetchFromGitHub {
          owner = "reuski";
          repo = "beebud";
          rev = "4d9ab0e2151e1a39c83028c92191f48d8d21f9f9";
          hash = "sha256-aujyuzKK+/Dg+I9Rx0U6+T4O3aEmVLPUFrqnvaoOXGk=";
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
        version = "0-unstable-2026-12-31";
        src = fetchFromGitHub {
          owner = "reuski";
          repo = "wahuu.games";
          rev = "8533c42fa069c0edb868260a787795f145a3114f";
          hash = "sha256-zH3X4VOZtXVr+zmKBeAX6D/1FJGgljuweGatxcBmfYg=";
        };
        npmDepsHash = "sha256-vEbtc/LroAaAB5Y4SMm9/DGp5wWPTHO6//71ElBnVjs=";
        entryPoint = "src/server/index.ts";
      };
    };
}
