# herdr-app-nix

Nix flake for [Herdr](https://github.com/herdrdev/herdr-app), packaged from
upstream source (Linux: x86_64, aarch64).

```sh
nix run .                 # run it
nix build .               # ./result/bin/herdr-app
nix flake update herdr-app  # follow upstream master
```

Pin a release instead of master by changing the input URL in `flake.nix`:
`git+https://github.com/herdrdev/herdr-app?ref=refs/tags/v0.1.21&submodules=1`.

NixOS / home-manager: add this flake as an input, then use
`inputs.herdr-app-nix.packages.${system}.default` or `overlays.default`
(provides `pkgs.herdr-app`).

## How the build works

- **libghostty-vt** (`vendor/ghostty` submodule) is built by
  `crates/ghostty-sys/build.rs` with Zig 0.16. `$ZIG` points at a wrapper that
  adds `--system <deps>`, where the deps come from ghostty's own
  `build.zig.zon.nix`, so Zig never touches the network. Zig is *not* in
  `nativeBuildInputs`: its setup hook would hijack the build phase.
- Git crates (llrt, quickjs-jit) use `allowBuiltinFetchGit`.
- GPUI loads Vulkan, Wayland, xkbcommon, X11 etc. at runtime; they are added
  to the binary's RPATH.
- `HERDR_APP_RELEASE` is left unset, which turns off self-update (Nix owns the
  install) and telemetry.

## Not included: herdr-core

The app needs `herdr-core` (`hc`) and offers to download it into
`~/.local/bin` on first start. A downloaded binary may not run on NixOS; point
the app at a working one with `core` in `~/.config/herdr-app/settings.json`, or
put `hc` on PATH.

## Development shell

`nix develop` from here gives cargo, Zig (via `$ZIG`), bun, just and the
runtime libraries on `LD_LIBRARY_PATH`. Run it in an upstream checkout.
