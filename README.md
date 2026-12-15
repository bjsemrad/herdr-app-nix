# herdr-app-nix

Nix flake for [Herdr](https://github.com/herdrdev/herdr-app) and
[herdr-core](https://github.com/herdrdev/herdr-core) (`hc`), on Linux (x86_64,
aarch64).

By default it installs **upstream's release binaries**: a ~40 MB download that
is patched for Nix and ready in seconds. If you'd rather compile everything
yourself, use the **`-from-source`** packages, which build from upstream's git
repos instead (see [Packages](#packages)).

## Try it

```sh
nix run github:bjsemrad/herdr-app-nix           # the app, herdr-core included
nix run github:bjsemrad/herdr-app-nix#hc -- --help
```

Already using Herdr on this machine? The window opens on your real setup. To
try it in isolation, use `HERDR_APP_HOME=$(mktemp -d) nix run ...`.

## Install

Install **one package, `herdr-app`**. It contains the app *and* herdr-core:
`bin/herdr-app`, `bin/hc` and `bin/herdr-core`. The `hc` you type in a
terminal is the same core the app runs, so you don't need to install
`herdr-core` separately.

### 1. Add the flake input

In your system or home-manager flake:

```nix
{
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

    herdr.url = "github:bjsemrad/herdr-app-nix";
    # Optional: build against your nixpkgs instead of this flake's pin
    # (shares dependencies with your system; this exact combination is untested).
    # herdr.inputs.nixpkgs.follows = "nixpkgs";
  };

  outputs = { nixpkgs, herdr, ... }@inputs: {
    nixosConfigurations.myhost = nixpkgs.lib.nixosSystem {
      specialArgs = { inherit inputs; };   # makes `inputs` available in modules
      modules = [ ./configuration.nix ];
    };
  };
}
```

### 2a. NixOS

```nix
# configuration.nix
{ pkgs, inputs, ... }:
{
  environment.systemPackages = [
    inputs.herdr.packages.${pkgs.stdenv.hostPlatform.system}.herdr-app
  ];
}
```

### 2b. home-manager (recommended)

Import the module and turn it on:

```nix
# home.nix
{ inputs, ... }:
{
  imports = [ inputs.herdr.homeManagerModules.default ];

  programs.herdr-app.enable = true;
}
```

Pass `inputs` through `extraSpecialArgs` (or `specialArgs` when home-manager
runs as a NixOS module). Or add the module to the `modules` list of your
`homeManagerConfiguration` / `home-manager.sharedModules` instead of `imports`.

| Option                       | Default                            | What it does                                                                  |
| ---------------------------- | ---------------------------------- | ----------------------------------------------------------------------------- |
| `programs.herdr-app.enable`  | `false`                            | Installs Herdr: `herdr-app`, `hc`, `herdr-core`, and the desktop entry        |
| `programs.herdr-app.fromSource` | `false`                          | `true`: compile Herdr and herdr-core from source instead of using upstream's release binaries |
| `programs.herdr-app.package` | release `herdr-app`, or `herdr-app-from-source` with `fromSource` (both include the core) | Any other package, e.g. `inputs.herdr.packages.${pkgs.stdenv.hostPlatform.system}.herdr-app-unwrapped`. Overrides `fromSource` |

There is no `settings` option on purpose. The app edits
`~/.config/herdr-app/settings.json` itself from its Settings screen, and a
home-manager-managed file would be read-only. (`homeModules.default` is the
same module under the newer output name.)

Without the module, `home.packages = [ inputs.herdr.packages.${pkgs.stdenv.hostPlatform.system}.herdr-app ];`
does the same thing.

### Alternative: the overlay

Instead of referring to `inputs.herdr.packages...`, add the overlay. You then
get `pkgs.herdr-app`, `pkgs.herdr-app-unwrapped` and `pkgs.herdr-core`, built
against your nixpkgs:

```nix
{ pkgs, inputs, ... }:
{
  nixpkgs.overlays = [ inputs.herdr.overlays.default ];
  environment.systemPackages = [ pkgs.herdr-app ];   # or home.packages
}
```

### 3. Rebuild and launch

Run `nixos-rebuild switch` / `home-manager switch`. Herdr shows up in your
launcher as **Herdr**, or run `herdr-app`. On first launch the app finds the
bundled core, so it should not offer to download one.

## Updating

Herdr and herdr-core can't update themselves when Nix installs them. Their
self-update stays off (the app only self-updates from its own install
folder), and `hc update` refuses a core in `/nix/store` ("belongs to nix").
Update through Nix instead:

```sh
nix flake update herdr     # in your config, then rebuild
```

Your terminals keep running across updates: they live in the core, not in the
window.

### For the maintainer of this flake

The release versions and sha256s are pinned in `nix/sources.json`.
`./update.sh` refreshes the file from upstream's own manifests
(`releases.herdr.dev/{app,core}/latest.json`). Run it, build, commit:

```sh
./update.sh                  # newest releases
./update.sh 0.1.21 0.1.23    # or: a given app version and core version
nix build .#herdr-app && git commit -am "herdr-app X, herdr-core Y"
```

The `-from-source` packages follow the `herdr-app` and `herdr-core` flake
inputs instead: `nix flake update herdr-app herdr-core`.

### Pinning a from-source release

The upstream sources are inputs of this flake, so you can pin them from your
own flake without forking:

```nix
inputs.herdr.inputs.herdr-app.url =
  "git+https://github.com/herdrdev/herdr-app?ref=refs/tags/v0.1.21&submodules=1";
inputs.herdr.inputs.herdr-core.url =
  "git+https://github.com/herdrdev/herdr-core?ref=refs/tags/v0.1.23&submodules=1";
```

Keep `submodules=1`: both builds need their `vendor/ghostty` submodule. The app
needs a core at least as new as its `distribution/core-version`.

## Packages

| Package                  | What it is                                                                              |
| ------------------------ | --------------------------------------------------------------------------------------- |
| `herdr-app` (default)    | Release build of the app, plus herdr-core: `bin/herdr-app`, `bin/hc`, `bin/herdr-core`  |
| `herdr-app-unwrapped`    | Release build of the app alone: it finds a core on PATH or offers to download one        |
| `herdr-core`             | Release build of the core alone, for machines without the app (e.g. `hc machine add`)    |
| `herdr-app-from-source`  | Like `herdr-app`, but compiled from source, with `herdr-core-from-source`               |
| `herdr-core-from-source` | Like `herdr-core`, but compiled from source                                              |

The bundled core is a fallback, not an override. The app still prefers `core`
in `~/.config/herdr-app/settings.json`, then any other `hc` earlier on your
PATH, as upstream intends.

To use the from-source build with home-manager:

```nix
programs.herdr-app = {
  enable = true;
  fromSource = true;
};
```

Using only the release packages never fetches the upstream sources. Nix fetches
the `herdr-app` and `herdr-core` inputs (about 260 MB, mostly ghostty twice)
only when you build a `-from-source` package.

### Release vs. source: telemetry

Upstream's release build sends one small anonymous usage report per day (no
terminal content; see upstream's `src/telemetry.rs`). A source build never
sends. To turn it off in the release build, set `"telemetry": false` in
`~/.config/herdr-app/settings.json`, or set `HERDR_TELEMETRY=0` or
`DO_NOT_TRACK=1` in the environment.

## How the build works

- **Release packages** (`nix/herdr-{app,core}-bin.nix`)
  - These fetch upstream's tarballs with the sha256 upstream publishes.
  - herdr-core is a static binary, so it's installed as-is.
  - The app gets `autoPatchelfHook` for the libraries it links, and
    `runtimeDependencies` for the ones GPUI loads at runtime (Vulkan,
    Wayland, xkbcommon, X11, GL, fontconfig, ALSA).
- **Source packages** (`nix/herdr-{app,core}-source.nix`)
  - Both build libghostty-vt from their `vendor/ghostty` submodules with Zig
    0.16 in a cargo build script. `$ZIG` points at `nix/zig-wrapper.nix`,
    which adds `--system <deps>`. The deps come from ghostty's own
    `build.zig.zon.nix`, so Zig never touches the network. Zig is *not* in
    `nativeBuildInputs`, because its setup hook would hijack the build phase.
  - The app's git crates (llrt, quickjs-jit) use `allowBuiltinFetchGit`.
    `HERDR_APP_RELEASE` is left unset, so self-update and telemetry are off.
  - The core's `aws-lc-sys` links nixpkgs' `aws-lc`. nixpkgs' Rust hook asks
    for the system copy rather than a bundled build.
- **Both** (`nix/common.nix`) share the desktop entry, the runtime library
  list, and the `hc` links and PATH wrapper.

## Development shell

`nix develop` gives cargo, Zig (via `$ZIG`), bun, just, `hc`, and the runtime
libraries on `LD_LIBRARY_PATH`. Run it in an upstream herdr-app checkout.
