{
  flake.overlays.proton = final: _prev: {
    proton-cachyos = final.mkProtonBinDerivation (finalAttrs: {
      pname = "proton-cachyos";
      version = "cachyos-11.0-20261204-slr";
      steamDisplayName = "Proton CachyOS x86_64-v3";

      variants.x86_64-linux = {
        toolName = "proton-${finalAttrs.version}-x86_64_v3";
        src = final.fetchzip {
          url = "https://github.com/CachyOS/proton-cachyos/releases/download/${finalAttrs.version}/${finalAttrs.toolName}.tar.xz";
          hash = "sha256-xmBPlvACMk1KS+REzPStORjRsPl7E+BKz7dWAZDRnSI=";
        };
      };

      meta = {
        description = "CachyOS Proton build for the Steam Linux Runtime (x86-64-v3)";
        homepage = "https://github.com/CachyOS/proton-cachyos";
        license = final.lib.licenses.bsd3;
      };
    });
  };
}
