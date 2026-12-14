{
  description = "Nix flake for Herdr (herdrdev/herdr-app), the native GPUI desktop client of herdr-core";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

    # Upstream source. vendor/ghostty is a git submodule the build needs.
    # Pin a release with e.g. `?ref=refs/tags/v0.1.21&submodules=1`;
    # bump with `nix flake update herdr-app`.
    herdr-app = {
      url = "git+https://github.com/herdrdev/herdr-app?submodules=1";
      flake = false;
    };
  };

  outputs =
    { self, nixpkgs, herdr-app }:
    let
      systems = [
        "x86_64-linux"
        "aarch64-linux"
      ];
      forAllSystems = f: nixpkgs.lib.genAttrs systems (system: f nixpkgs.legacyPackages.${system});
    in
    {
      packages = forAllSystems (pkgs: rec {
        herdr-app = pkgs.callPackage ./nix/package.nix { src = self.inputs.herdr-app; };
        default = herdr-app;
      });

      apps = forAllSystems (pkgs: rec {
        herdr-app = {
          type = "app";
          program = nixpkgs.lib.getExe self.packages.${pkgs.stdenv.hostPlatform.system}.herdr-app;
        };
        default = herdr-app;
      });

      overlays.default = final: _prev: {
        herdr-app = final.callPackage ./nix/package.nix { src = herdr-app; };
      };

      # For hacking on an upstream checkout: `nix develop /path/to/herdr-app-nix`.
      devShells = forAllSystems (
        pkgs:
        let
          pkg = self.packages.${pkgs.stdenv.hostPlatform.system}.herdr-app;
        in
        {
          default = pkgs.mkShell {
            inputsFrom = [ pkg ];
            packages = with pkgs; [
              clippy
              rustfmt
              rust-analyzer
              just
              bun
            ];
            ZIG = pkg.zigWrapper;
            LD_LIBRARY_PATH = pkgs.lib.makeLibraryPath pkg.runtimeLibs;
          };
        }
      );

      formatter = forAllSystems (pkgs: pkgs.nixfmt);
    };
}
