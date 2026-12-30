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
        version = "0-unstable-2026-12-30";
        src = fetchFromGitHub {
          owner = "reuski";
          repo = "reuski.dev";
          rev = "4406910823f7c3d0afc83f8412f9c4abd7ff16f0";
          hash = "sha256-bCr7exbyClmCF63fhiAJp+PGtH4ks0R0VRnZJQh7Y04=";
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
        version = "0-unstable-2026-12-30";
        src = fetchFromGitHub {
          owner = "reuski";
          repo = "beebud";
          rev = "c124e635846164df4ee95e3cdd3dade818c116fc";
          hash = "sha256-i+fO8EUaK58CcCXBiNPSK51BVAEN3gl/b/yeIuJg5uQ=";
        };
        npmDepsHash = "sha256-FDJ/ObwDkLYVKNa/31X9ypzN6qU2j7y6NsHzoI6le4Y=";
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
