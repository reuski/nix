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
          rev = "f1e02aa0bc477a31e532143263562eb954338f43";
          hash = "sha256-NKhA+KwJPSNXaF1xw9Oq4GuGF3KOpUw73eYN28MhFaI=";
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
          rev = "d3dd83d227ce2865cd3de4cd2c2acca7bb461fdd";
          hash = "sha256-WiIVIm4ZujkjgMqBg83l6x8qcyJsxuMDnrujt5aEkGs=";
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
          rev = "84d7f4529d95d05e9e4030a348cff701abbc5d94";
          hash = "sha256-561bYIH2itY+f/ESHSDKDFpKkbDzRV36IPHVkOVcVWY=";
        };
        npmDepsHash = "sha256-deshiAlmHYeJWTFWyai753osRz/P/L/iycu+ERidoco=";
        entryPoint = "src/server/index.ts";
      };
    };
}
