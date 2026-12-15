{
  description = "Nix flake for Herdr: the desktop app (herdrdev/herdr-app) and herdr-core (herdrdev/herdr-core)";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

    # Upstream sources, only for the *-from-source packages (the default
    # packages use upstream's releases, pinned in nix/sources.json by
    # ./update.sh). Both build libghostty-vt from a vendor/ghostty git
    # submodule, hence `submodules=1`. Follow master with
    # `nix flake update herdr-app herdr-core`, or pin a release with
    # `?ref=refs/tags/vX.Y.Z&submodules=1`.
    herdr-app = {
      url = "git+https://github.com/herdrdev/herdr-app?submodules=1";
      flake = false;
    };
    herdr-core = {
      url = "git+https://github.com/herdrdev/herdr-core?submodules=1";
      flake = false;
    };
  };

  outputs =
    {
      self,
      nixpkgs,
      herdr-app,
      herdr-core,
    }:
    let
      systems = [
        "x86_64-linux"
        "aarch64-linux"
      ];
      forAllSystems =
        f: nixpkgs.lib.genAttrs systems (system: f (nixpkgs.legacyPackages.${system}.extend self.overlays.default));
    in
    {
      # Upstream's release binaries (quick: a ~40 MB download):
      #   herdr-app            the app with herdr-core (hc) included
      #   herdr-app-unwrapped  the app alone; it finds or downloads a core itself
      #   herdr-core           the core alone
      # Built from the upstream sources above (slow: clones and compiles):
      #   herdr-app-from-source, herdr-core-from-source
      overlays.default = final: _prev: {
        herdr-core = final.callPackage ./nix/herdr-core-bin.nix { };
        herdr-app = final.callPackage ./nix/herdr-app-bin.nix { inherit (final) herdr-core; };
        herdr-app-unwrapped = final.herdr-app.override { herdr-core = null; };

        herdr-core-from-source = final.callPackage ./nix/herdr-core-source.nix { src = herdr-core; };
        herdr-app-from-source = final.callPackage ./nix/herdr-app-source.nix {
          src = herdr-app;
          herdr-core = final.herdr-core-from-source;
        };
      };

      # programs.herdr-app.enable. `homeModules` is the newer name for the
      # same output; both point at one module.
      homeManagerModules.default = import ./nix/hm-module.nix self;
      homeModules.default = self.homeManagerModules.default;

      packages = forAllSystems (pkgs: {
        inherit (pkgs)
          herdr-app
          herdr-app-unwrapped
          herdr-core
          herdr-app-from-source
          herdr-core-from-source
          ;
        default = pkgs.herdr-app;
      });

      apps = forAllSystems (pkgs: {
        herdr-app = {
          type = "app";
          program = pkgs.lib.getExe pkgs.herdr-app;
          meta.description = pkgs.herdr-app.meta.description;
        };
        hc = {
          type = "app";
          program = pkgs.lib.getExe pkgs.herdr-core;
          meta.description = pkgs.herdr-core.meta.description;
        };
        default = self.apps.${pkgs.stdenv.hostPlatform.system}.herdr-app;
      });

      # For hacking on an upstream herdr-app checkout: `nix develop /path/to/herdr-app-nix`.
      devShells = forAllSystems (pkgs: {
        default = pkgs.mkShell {
          inputsFrom = [ pkgs.herdr-app-from-source ];
          packages = with pkgs; [
            clippy
            rustfmt
            rust-analyzer
            just
            bun
            pkgs.herdr-core # not `herdr-core`: that name is the flake input here
          ];
          ZIG = pkgs.herdr-app-from-source.zigWrapper;
          LD_LIBRARY_PATH = pkgs.lib.makeLibraryPath pkgs.herdr-app-from-source.runtimeLibs;
        };
      });

      formatter = forAllSystems (pkgs: pkgs.nixfmt);
    };
}
