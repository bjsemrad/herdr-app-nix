# What the prebuilt and the from-source herdr-app share.
{
  lib,
  makeDesktopItem,
  fontconfig,
  freetype,
  libxkbcommon,
  wayland,
  vulkan-loader,
  libGL,
  libx11,
  libxcb,
  libxcursor,
  libxi,
  libxrandr,
  alsa-lib,
}:

{
  # Loaded at runtime (dlopen) by GPUI / wgpu, so the linker can't see them:
  # they go on the binary's RPATH.
  runtimeLibs = [
    fontconfig
    freetype
    libxkbcommon
    wayland
    vulkan-loader
    libGL
    libx11
    libxcb
    libxcursor
    libxi
    libxrandr
    alsa-lib
  ];

  desktopItem = makeDesktopItem {
    name = "herdr-app";
    desktopName = "Herdr";
    comment = "Terminals and coding agents that keep running";
    exec = "herdr-app";
    icon = "herdr-app";
    categories = [ "Development" ];
    startupWMClass = "herdr-app";
  };

  # Run in postFixup, after $out/bin/herdr-app is in place. With a core:
  # - `hc` and `herdr-core` are linked into bin/, so installing the app alone
  #   puts the CLI in the shell, and it is the same core the app runs.
  # - The wrapper adds the core at the *end* of PATH, which covers `nix run`.
  #   An `hc` the person put on PATH (or `core` in settings.json) still wins,
  #   as the app's lookup intends.
  # The binary ends up as bin/.herdr-app-wrapped with no herdr-app.svg beside
  # it, which is also what keeps a release build's self-update off
  # (src/update.rs: find_root).
  # addRpath = false when autoPatchelfHook runs: it rewrites the RPATH after
  # postFixup, so it gets runtimeLibs through runtimeDependencies instead.
  finishApp =
    {
      runtimeLibs,
      herdr-core,
      addRpath ? true,
    }:
    lib.optionalString addRpath ''
      patchelf --add-rpath ${lib.makeLibraryPath runtimeLibs} $out/bin/herdr-app
    ''
    + lib.optionalString (herdr-core != null) ''
      wrapProgram $out/bin/herdr-app --suffix PATH : ${lib.makeBinPath [ herdr-core ]}
      ln -s ${herdr-core}/bin/herdr-core $out/bin/herdr-core
      ln -s ${herdr-core}/bin/hc $out/bin/hc
    '';
}
