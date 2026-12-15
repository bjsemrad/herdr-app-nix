{
  lib,
  rustPlatform,
  callPackage,
  pkg-config,
  aws-lc,
  src,
}:

let
  cargoToml = lib.importTOML "${src}/crates/herdr-core/Cargo.toml";
  zigWrapper = callPackage ./zig-wrapper.nix { } "${src}/vendor/ghostty";
in
rustPlatform.buildRustPackage {
  pname = "herdr-core";
  inherit (cargoToml.package) version;
  inherit src;

  cargoLock.lockFile = "${src}/Cargo.lock";

  # aws-lc-sys links nixpkgs' AWS-LC (the cargo hook sets AWS_LC_SYS_USE_SYSTEM).
  nativeBuildInputs = [ pkg-config ];
  buildInputs = [ aws-lc ];

  cargoBuildFlags = [
    "-p"
    "herdr-core"
  ];

  env = {
    ZIG = zigWrapper;
    ZIG_GLOBAL_CACHE_DIR = "/tmp/zig-global-cache";
  };

  # The suite starts cores, shells and network peers; upstream CI runs it.
  doCheck = false;

  # Its own installer puts `hc` beside herdr-core; both names are the CLI.
  postInstall = ''
    ln -s herdr-core $out/bin/hc
  '';

  passthru = { inherit zigWrapper; };

  meta = {
    description = "herdr-core (hc): runs terminals and coding agents that keep running, for Herdr (built from source)";
    homepage = "https://github.com/herdrdev/herdr-core";
    license = lib.licenses.asl20;
    mainProgram = "hc";
    platforms = lib.platforms.linux;
  };
}
