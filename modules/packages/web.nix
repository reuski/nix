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
      nodejs = final.nodejs_latest;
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
        version = "0-unstable-2026-12-25";
        src = fetchFromGitHub {
          owner = "reuski";
          repo = "reuski.dev";
          rev = "2a6b64643823c051eebea5ce0b6016cad88c2e7e";
          hash = "sha256-JuA3vdb+/Oi31xeojo1xJf8sjTVS4W8/YuNByIIa5I8=";
        };
        npmDepsHash = "sha256-neWDs0Mvt0h0HOOZ4bQUFXqA7YpiRM1+Fa3fXAJvkhw=";
        installPhase = ''
          runHook preInstall
          cp -r _site $out
          runHook postInstall
        '';
      };

      web-beebud = nodeService {
        pname = "beebud";
        version = "0-unstable-2026-12-25";
        src = fetchFromGitHub {
          owner = "reuski";
          repo = "beebud";
          rev = "28119cbc662fbaed8b2d4d01a2ba0720a4efe3d3";
          hash = "sha256-xdR+JWQ+Qy49jMWZHee5QswzuUwppjc5vQ7Sq9bhjdo=";
        };
        npmDepsHash = "sha256-+GEY6HDHVqq4nNkt3cTqunc0/BIm+KUCN+v7Df1jF4o=";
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
        npmDepsHash = "sha256-IdjQX/5dK3Rp1vUZrYEtvT/lwYtR0kR/CSGuAHfUueE=";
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
        version = "0-unstable-2026-12-25";
        src = fetchFromGitHub {
          owner = "reuski";
          repo = "wahuu.games";
          rev = "a3b6418aad6218678e7d4cf2cb58f4a5c3793dad";
          hash = "sha256-G398wdXcaEfu2eM8e/pRGSW47EUITaADjwMLq15zhRM=";
        };
        npmDepsHash = "sha256-deshiAlmHYeJWTFWyai753osRz/P/L/iycu+ERidoco=";
        entryPoint = "src/server/index.ts";
      };
    };
}
