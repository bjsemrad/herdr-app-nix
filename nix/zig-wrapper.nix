# A `zig` for $ZIG: herdr-app's and herdr-core's build.rs run `zig build ...`
# on their vendor/ghostty submodule with fixed flags. This adds `--system` so
# Zig reads the packages Nix prefetched (from ghostty's own zon2nix file)
# instead of the network.
#
# Zig is passed by path, not put in nativeBuildInputs: its setup hook would
# replace the derivation's build phase with `zig build`.
{
  lib,
  callPackage,
  writeShellScript,
  zig_0_16,
}:

ghostty:

let
  deps = callPackage "${ghostty}/build.zig.zon.nix" { inherit zig_0_16; };
in
(writeShellScript "zig" ''
  if [ "$1" = build ]; then
    shift
    exec ${lib.getExe zig_0_16} build --system ${deps} "$@"
  fi
  exec ${lib.getExe zig_0_16} "$@"
'').overrideAttrs
  { passthru.zigDeps = deps; }
