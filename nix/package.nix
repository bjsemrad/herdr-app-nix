{
  lib,
  stdenv,
  rustPlatform,
  callPackage,
  writeShellScript,
  src,
  zig_0_16,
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

  # Zig packages libghostty-vt fetches, prefetched by Nix (ghostty ships this
  # zon2nix file), so the Zig build in ghostty-sys/build.rs runs offline.
  zigDeps = callPackage "${src}/vendor/ghostty/build.zig.zon.nix" { zig_0_16 = zig_0_16; };

  # build.rs runs `zig build ...` with fixed flags; this wrapper adds
  # `--system` so Zig reads the prefetched packages instead of the network.
  zigWrapper = writeShellScript "zig" ''
    if [ "$1" = build ]; then
      shift
      exec ${lib.getExe zig_0_16} build --system ${zigDeps} -Dcpu=baseline "$@"
    fi
    exec ${lib.getExe zig_0_16} "$@"
  '';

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

  # zig_0_16 is deliberately not here: its setup hook would replace the
  # build phase with `zig build`. build.rs finds it through $ZIG instead.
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

  postFixup = ''
    patchelf --add-rpath ${lib.makeLibraryPath runtimeLibs} $out/bin/herdr-app
  '';

  passthru = { inherit runtimeLibs zigDeps zigWrapper; };

  meta = {
    description = "Native desktop client of herdr-core: terminals and coding agents that keep running";
    homepage = "https://github.com/herdrdev/herdr-app";
    license = lib.licenses.asl20;
    mainProgram = "herdr-app";
    platforms = lib.platforms.linux;
  };
}
