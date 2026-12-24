{
  inputs,
  lib,
  ...
}:
{
  flake.overlays.web =
    final: _prev:
    let
      inherit (final)
        bun
        cacert
        fetchFromGitHub
        makeWrapper
        playwright-driver
        stdenvNoCC
        ;

      playwrightFirefox = playwright-driver.selectBrowsers {
        withChromium = false;
        withWebkit = false;
        withFfmpeg = false;
        withChromiumHeadlessShell = false;
      };

      bunDeps =
        {
          name,
          src,
          hash,
        }:
        stdenvNoCC.mkDerivation {
          inherit
            name
            src
            ;
          nativeBuildInputs = [
            bun
            cacert
          ];
          impureEnvVars = lib.fetchers.proxyImpureEnvVars;
          outputHashAlgo = "sha256";
          outputHashMode = "recursive";
          outputHash = hash;
          dontConfigure = true;
          dontFixup = true;
          dontBuild = true;
          installPhase = ''
            export HOME=$TMPDIR
            bun install --frozen-lockfile --no-progress --ignore-scripts
            mkdir -p $out
            cp -r node_modules $out/
          '';
        };

      bunApp =
        {
          pname,
          version,
          src,
          depsHash,
          buildCommand ? "bun run build",
          installPhase,
        }:
        stdenvNoCC.mkDerivation (
          finalAttrs:
          let
            deps = bunDeps {
              name = "${pname}-${finalAttrs.version}-bun-deps";
              inherit src;
              hash = finalAttrs.depsHash;
            };
          in
          {
            inherit
              pname
              version
              src
              ;
            depsHash = depsHash;
            nativeBuildInputs = [
              bun
              makeWrapper
            ];
            NODE_ENV = "production";
            configurePhase = ''
              runHook preConfigure
              # writable copy: some builds patch node_modules in place
              cp -R ${deps}/node_modules node_modules
              chmod -R u+w node_modules
              runHook postConfigure
            '';
            buildPhase = ''
              runHook preBuild
              export HOME=$TMPDIR
              export BUN_INSTALL_CACHE_DIR=$TMPDIR/cache
              ${buildCommand}
              runHook postBuild
            '';
            installPhase = ''
              nodeModules=${deps}/node_modules
              runHook preInstall
              ${installPhase}
              runHook postInstall
            '';
            passthru.npmDeps = deps;
          }
        );
    in
    {
      web-reuski-dev = bunApp {
        pname = "reuski-dev";
        version = "0-unstable-2026-08-31";
        src = fetchFromGitHub {
          owner = "reuski";
          repo = "reuski.dev";
          rev = "910b001d50553d4957bc982aee63de726ba59fe2";
          hash = "sha256-j7v4qEjofg6EH99Tdb6vOHq1iPo9VrpJPJJlXEvdklI=";
        };
        depsHash = "sha256-KIsFYH+6fAIUZ7ZdryBZDA7RIw5+M+/DHtHXD2HY2+U=";
        installPhase = ''
          cp -r _site $out
        '';
      };

      web-beebud = final.buildNpmPackage {
        pname = "beebud";
        version = "0-unstable-2026-08-31";
        src = fetchFromGitHub {
          owner = "reuski";
          repo = "beebud";
          rev = "5159629e5e2ef73d55299c67c16651497f5b17b3";
          hash = "sha256-foxd0EbuqONcrtdRnLPXRX8KOQpRQcffnxh9uXV+Sa4=";
        };
        nodejs = final.nodejs_latest;
        npmDepsHash = "sha256-+GEY6HDHVqq4nNkt3cTqunc0/BIm+KUCN+v7Df1jF4o=";
        nativeBuildInputs = [ makeWrapper ];
        postInstall = ''
          makeWrapper ${lib.getExe final.nodejs_latest} $out/bin/web-beebud \
            --add-flags "$out/lib/node_modules/beebud/build/index.js"
        '';
      };

      web-juttu =
        let
          pname = "juttu";
          version = "0-unstable-${builtins.substring 0 7 (inputs.juttu.rev or "unknown")}";
          src = inputs.juttu.outPath;
        in
        if builtins.pathExists "${src}/package-lock.json" then
          final.buildNpmPackage {
            inherit pname version src;
            nodejs = final.nodejs_26;
            npmDepsHash = "sha256-WLQwd34kP/5O+Ztt4mRaCFDYYQWnhUwM0Cw0PZHRIkM=";
            nativeBuildInputs = [ makeWrapper ];
            postInstall = ''
              makeWrapper ${lib.getExe final.nodejs_26} $out/bin/web-juttu \
                --add-flags "$out/lib/node_modules/juttu/build/index.js"
            '';
          }
        else
          # Remove once the private input advances to the Node release.
          bunApp {
            inherit pname version src;
            depsHash = "sha256-9AqOAJ3yMUcRxI3RUvWs4s1F4EdVbpz31fLHUMUbRic=";
            buildCommand = "bun ./node_modules/vite/bin/vite.js build";
            installPhase = ''
              mkdir -p $out
              cp -r build $out/build
              ln -s "$nodeModules" $out/node_modules
              makeWrapper ${lib.getExe bun} $out/bin/web-juttu \
                --add-flags "$out/build/index.js"
            '';
          };

      web-hevi-live = final.buildNpmPackage {
        pname = "hevi-live";
        version = "0-unstable-${builtins.substring 0 7 (inputs.hevi-live.rev or "unknown")}";
        src = inputs.hevi-live.outPath;
        nodejs = final.nodejs_26;
        npmDepsHash = "sha256-/zSIsBcUrpINVGLKfxPW+0ml4lxK8nPD3EG+Ozrk8SU=";
        nativeBuildInputs = [ makeWrapper ];
        installPhase = ''
          runHook preInstall
          mkdir -p $out/node_modules
          cp -r dist package.json $out/
          cp -r node_modules/htmlrewriter $out/node_modules/
          # Use the driver that matches the Firefox revision in PLAYWRIGHT_BROWSERS_PATH.
          ln -s ${playwright-driver} $out/node_modules/playwright-core
          makeWrapper ${lib.getExe final.nodejs_26} $out/bin/web-hevi-live \
            --add-flags "$out/dist/web.js"
          makeWrapper ${lib.getExe final.nodejs_26} $out/bin/sync-hevi-live \
            --set PLAYWRIGHT_BROWSERS_PATH ${playwrightFirefox} \
            --add-flags "$out/dist/sync.js"
          runHook postInstall
        '';
      };

      web-wahuu-games = bunApp {
        pname = "wahuu-games";
        version = "0-unstable-2026-12-19";
        src = fetchFromGitHub {
          owner = "reuski";
          repo = "wahuu.games";
          rev = "1bdf7eff0298432800c6410310fbe5eb62368d14";
          hash = "sha256-y7Zu2T4MJV4mkbC0M+tYb+TmppHUqGnhqMhQ0PwFQe4=";
        };
        depsHash = "sha256-lzgepccrjpQxSy0YYs4YX5V4XeEnHHSO8PFeTeKZA/w=";
        installPhase = ''
          mkdir -p $out/bin
          cp -r src dist index.html $out/
          ln -s "$nodeModules" $out/node_modules
          makeWrapper ${lib.getExe bun} $out/bin/web-wahuu-games \
            --add-flags "$out/src/server/index.ts"
        '';
      };
    };
}
