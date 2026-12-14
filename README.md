# herdr-app-nix

Nix flake for [Herdr](https://github.com/herdrdev/herdr-app) and
[herdr-core](https://github.com/herdrdev/herdr-core) (`hc`), built from
upstream source (Linux: x86_64, aarch64).

```sh
nix run .                    # the app, with herdr-core included
nix run .#hc -- --help       # herdr-core's CLI
nix build .#herdr-core       # ./result/bin/{herdr-core,hc}
nix flake update herdr-app herdr-core   # follow upstream master
```

## Packages

| Package               | What it is                                                         |
| --------------------- | ------------------------------------------------------------------ |
| `herdr-app` (default) | The app, with this flake's `herdr-core` at the end of its PATH      |
| `herdr-app-unwrapped` | The app alone: it finds a core on PATH or offers to download one    |
| `herdr-core`          | The core: `bin/herdr-core` and `bin/hc`                             |

The bundled core is a fallback, not an override. The app still prefers `core`
in `~/.config/herdr-app/settings.json`, then any `hc` already on your PATH, as
upstream intends. To use it from a terminal too, install `herdr-core` as well,
so the `hc` you type is the same one the app runs.

`hc update` refuses to replace a core in `/nix/store` ("belongs to nix"):
update with `nix flake update` instead.

## Using it from another flake

```nix
inputs.herdr.url = "github:bjsemrad/herdr-app-nix";

environment.systemPackages = [
  inputs.herdr.packages.${system}.herdr-app
  inputs.herdr.packages.${system}.herdr-core
];
```

Optionally, use the overlay instead. It builds against *your* nixpkgs rather
than this flake's pin (fewer duplicate store paths), and gives you
`pkgs.herdr-app`, `pkgs.herdr-app-unwrapped` and `pkgs.herdr-core`:

```nix
nixpkgs.overlays = [ inputs.herdr.overlays.default ];
environment.systemPackages = [ pkgs.herdr-app pkgs.herdr-core ];
```

To pin a release instead of master, override the inputs:
`git+https://github.com/herdrdev/herdr-app?ref=refs/tags/v0.1.21&submodules=1`
(and the same for herdr-core).

## How the build works

- **libghostty-vt.** Both projects build it from their `vendor/ghostty`
  submodules with Zig 0.16 in a cargo build script. `$ZIG` points at
  `nix/zig-wrapper.nix`, which adds `--system <deps>`. The deps come from
  ghostty's own `build.zig.zon.nix`, so Zig never touches the network. Zig is
  *not* in `nativeBuildInputs`, because its setup hook would hijack the build
  phase.
- **herdr-app**
  - Git crates (llrt, quickjs-jit) use `allowBuiltinFetchGit`.
  - GPUI loads Vulkan, Wayland, xkbcommon, X11 and others at runtime, so they
    are added to the binary's RPATH.
  - `HERDR_APP_RELEASE` is left unset. That turns off self-update (Nix owns
    the install) and telemetry.
- **herdr-core.** `aws-lc-sys` links nixpkgs' `aws-lc`.

## Development shell

`nix develop` gives cargo, Zig (via `$ZIG`), bun, just, `hc`, and the runtime
libraries on `LD_LIBRARY_PATH`. Run it in an upstream herdr-app checkout.
