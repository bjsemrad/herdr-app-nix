{
  lib,
  stdenv,
  rustPlatform,
  callPackage,
  src,
  # The core the app runs. null: the app finds or downloads one itself.
  herdr-core ? null,
  pkg-config,
  llvmPackages,
  makeWrapper,
  copyDesktopItems,
  makeDesktopItem,
  fontconfig,
  freetype,
  libxkbcommon,
  wayland,
  vulkan-loader,
  libGL,
  xorg,
  alsa-lib,
  openssl,
  zlib,
  zstd,
}:

let
  cargoToml = lib.importTOML "${src}/Cargo.toml";

  # ghostty-sys/build.rs passes an explicit -Dtarget, so Zig builds for the
  # baseline CPU of that target, not this machine's.
  zigWrapper = callPackage ./zig-wrapper.nix { } "${src}/vendor/ghostty";

  # Loaded at runtime (dlopen) by GPUI / wgpu.
  runtimeLibs = [
    fontconfig
    freetype
    libxkbcommon
    wayland
    vulkan-loader
    libGL
    xorg.libX11
    xorg.libxcb
    xorg.libXcursor
    xorg.libXi
    xorg.libXrandr
    alsa-lib
  ];
in
rustPlatform.buildRustPackage {
  pname = "herdr-app";
  inherit (cargoToml.package) version;
  inherit src;

  cargoLock = {
    lockFile = "${src}/Cargo.lock";
    # llrt and quickjs-jit come from git.
    allowBuiltinFetchGit = true;
  };

  nativeBuildInputs = [
    pkg-config
    llvmPackages.clang
    rustPlatform.bindgenHook
    makeWrapper
    copyDesktopItems
  ];

  buildInputs = runtimeLibs ++ [
    openssl
    zlib
    zstd
  ];

  env = {
    ZIG = zigWrapper;
    # Zig wants a writable global cache.
    ZIG_GLOBAL_CACHE_DIR = "/tmp/zig-global-cache";
    # HERDR_APP_RELEASE is deliberately unset: it turns on self-update (Nix
    # owns this install, src/update.rs) and telemetry (src/telemetry.rs).
  };

  # The test suite needs a GPU/display and network-free core; CI runs it.
  doCheck = false;

  postInstall = ''
    install -Dm644 assets/icons/herdr-ui-icon-clean.svg \
      $out/share/icons/hicolor/scalable/apps/herdr-app.svg
  '';

  desktopItems = [
    (makeDesktopItem {
      name = "herdr-app";
      desktopName = "Herdr";
      comment = "Terminals and coding agents that keep running";
      exec = "herdr-app";
      icon = "herdr-app";
      categories = [ "Development" ];
      startupWMClass = "herdr-app";
    })
  ];

  # With a bundled core:
  # - `hc` and `herdr-core` are linked into bin/, so installing this package
  #   alone puts the CLI in the shell, and it is the same core the app runs.
  # - The wrapper adds the core at the *end* of PATH, which covers `nix run`.
  #   An `hc` the person put on PATH (or `core` in settings.json) still wins,
  #   as the app's lookup intends.
  postFixup = ''
    patchelf --add-rpath ${lib.makeLibraryPath runtimeLibs} $out/bin/herdr-app
  ''
  + lib.optionalString (herdr-core != null) ''
    wrapProgram $out/bin/herdr-app --suffix PATH : ${lib.makeBinPath [ herdr-core ]}
    ln -s ${herdr-core}/bin/herdr-core $out/bin/herdr-core
    ln -s ${herdr-core}/bin/hc $out/bin/hc
  '';

  passthru = { inherit runtimeLibs zigWrapper herdr-core; };

  meta = {
    description = "Native desktop client of herdr-core: terminals and coding agents that keep running";
    homepage = "https://github.com/herdrdev/herdr-app";
    license = lib.licenses.asl20;
    mainProgram = "herdr-app";
    platforms = lib.platforms.linux;
  };
}
