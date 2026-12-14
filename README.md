# herdr-app-nix

Nix flake for [Herdr](https://github.com/herdrdev/herdr-app) and
[herdr-core](https://github.com/herdrdev/herdr-core) (`hc`), built from
upstream source (Linux: x86_64, aarch64).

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
| `programs.herdr-app.package` | this flake's `herdr-app` (with core) | E.g. `inputs.herdr.packages.${pkgs.stdenv.hostPlatform.system}.herdr-app-unwrapped` |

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

Herdr and herdr-core can't update themselves when Nix installs them. The app's
self-update is compiled out, and `hc update` refuses a core in `/nix/store`
("belongs to nix"). Update through Nix instead.

- **To get this flake's latest pins:** in your config, run
  `nix flake update herdr`, then rebuild.
- **To follow upstream master directly**, without waiting for this repo, run
  this in a clone of it: `nix flake update herdr-app herdr-core`.

Your terminals keep running across updates: they live in the core, not in the
window.

### Pinning a release

Upstream sources are inputs of this flake, so you can pin them from your own
flake without forking:

```nix
inputs.herdr.inputs.herdr-app.url =
  "git+https://github.com/herdrdev/herdr-app?ref=refs/tags/v0.1.21&submodules=1";
inputs.herdr.inputs.herdr-core.url =
  "git+https://github.com/herdrdev/herdr-core?ref=refs/tags/v0.1.23&submodules=1";
```

Keep `submodules=1`: both builds need their `vendor/ghostty` submodule. The app
needs a core at least as new as its `distribution/core-version`.

## Packages

| Package               | What it is                                                            |
| --------------------- | --------------------------------------------------------------------- |
| `herdr-app` (default) | The app plus herdr-core: `bin/herdr-app`, `bin/hc`, `bin/herdr-core`  |
| `herdr-app-unwrapped` | The app alone: it finds a core on PATH or offers to download one      |
| `herdr-core`          | Just the core, for machines without the app (e.g. `hc machine add`)   |

The bundled core is a fallback, not an override. The app still prefers `core`
in `~/.config/herdr-app/settings.json`, then any other `hc` earlier on your
PATH, as upstream intends.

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
