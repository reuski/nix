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
        version = "0-unstable-2026-12-29";
        src = fetchFromGitHub {
          owner = "reuski";
          repo = "reuski.dev";
          rev = "3f8abd107747ce81e4e634205b28d726e19c9ce9";
          hash = "sha256-w4FyTkulmnUPAvPoID13SbtSdmV1UggBcreNmQvP0Lk=";
        };
        npmDepsHash = "sha256-B/MU86VHPsy4Mz/5OShECT9dajxLN/MiJpkPmYZwBPc=";
        installPhase = ''
          runHook preInstall
          cp -r _site $out
          runHook postInstall
        '';
      };

      web-beebud = nodeService {
        pname = "beebud";
        version = "0-unstable-2026-12-29";
        src = fetchFromGitHub {
          owner = "reuski";
          repo = "beebud";
          rev = "904e4a412838268e2346f5a4c21c42f61aa35782";
          hash = "sha256-ag04/FkEnGn1Ep1NetFjXt+ls3ONUrn0A6RCOgjVC+U=";
        };
        npmDepsHash = "sha256-u9CxVnDvVo7LMGmTrE/igUBSuL+/8+VVafIg7mtUv4c=";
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
        npmDepsHash = "sha256-w6qh4RLaDH6ZygE3j7TUjAUa5CRZ7Vc6Cz1ttbGqY6w=";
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
        version = "0-unstable-2026-12-29";
        src = fetchFromGitHub {
          owner = "reuski";
          repo = "wahuu.games";
          rev = "30dfad9ee8ea190481eb7b2ae6e27d1995ebac6c";
          hash = "sha256-/0oZey7/RRBOm/6a/McckH4bDjYoRcPNe5LNQWB0S4M=";
        };
        npmDepsHash = "sha256-vEbtc/LroAaAB5Y4SMm9/DGp5wWPTHO6//71ElBnVjs=";
        entryPoint = "src/server/index.ts";
      };
    };
}
