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
        version = "0-unstable-2026-12-24";
        src = fetchFromGitHub {
          owner = "reuski";
          repo = "reuski.dev";
          rev = "efad06234cccbedac9edd8b84f0b32ac0cb8688c";
          hash = "sha256-Z3a87XugWmyn0o64UHRH3Nm7Etd72Pynz38rx8Qs0og=";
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
        version = "0-unstable-2026-12-24";
        src = fetchFromGitHub {
          owner = "reuski";
          repo = "beebud";
          rev = "f5894c517be85c450ababb0e7b4364ab59ba2850";
          hash = "sha256-M/yIxg8lEFXRA3aQbJaqDWlT5AhJ8twDcjMzSt9hDkI=";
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
        version = "0-unstable-2026-12-24";
        src = fetchFromGitHub {
          owner = "reuski";
          repo = "wahuu.games";
          rev = "3cb319a240135fb4614d731526b69d8ea022e707";
          hash = "sha256-itPUM/1sctOhMiU8k1ZQ7r79BQCgZtBsNEN9mThcd0E=";
        };
        npmDepsHash = "sha256-D/+IKESPmufen/cmsA/kSX77eaeUb4NnPiM6QxyhN+4=";
        entryPoint = "src/server/index.ts";
      };
    };
}
