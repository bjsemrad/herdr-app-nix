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
  openssl,
  zlib,
  zstd,
}:

let
  cargoToml = lib.importTOML "${src}/Cargo.toml";

  # ghostty-sys/build.rs passes an explicit -Dtarget, so Zig builds for the
  # baseline CPU of that target, not this machine's.
  zigWrapper = callPackage ./zig-wrapper.nix { } "${src}/vendor/ghostty";

  common = callPackage ./common.nix { };
  inherit (common) runtimeLibs;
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

  desktopItems = [ common.desktopItem ];

  postFixup = common.finishApp { inherit runtimeLibs herdr-core; };

  passthru = { inherit runtimeLibs zigWrapper herdr-core; };

  meta = {
    description = "Native desktop client of herdr-core: terminals and coding agents that keep running (built from source)";
    homepage = "https://github.com/herdrdev/herdr-app";
    license = lib.licenses.asl20;
    mainProgram = "herdr-app";
    platforms = lib.platforms.linux;
  };
}
