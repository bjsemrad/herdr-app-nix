# home-manager module: programs.herdr-app.
#
# No `settings` option on purpose: the app edits
# ~/.config/herdr-app/settings.json itself (its Settings screen), and a
# home-manager-managed file would be a read-only link into the store.
self:
{
  config,
  lib,
  pkgs,
  ...
}:

let
  cfg = config.programs.herdr-app;
  flakePkgs = self.packages.${pkgs.stdenv.hostPlatform.system};
in
{
  options.programs.herdr-app = {
    enable = lib.mkEnableOption "Herdr, the desktop app for terminals and coding agents that keep running (includes herdr-core, `hc`)";

    fromSource = lib.mkOption {
      type = lib.types.bool;
      default = false;
      example = true;
      description = ''
        Compile Herdr and herdr-core from upstream's source instead of
        installing upstream's release binaries. This clones about 260 MB and
        builds for a long while on each update, unless a binary cache has the
        result. Ignored when `package` is set.
      '';
    };

    package = lib.mkOption {
      type = lib.types.package;
      default = if cfg.fromSource then flakePkgs.herdr-app-from-source else flakePkgs.herdr-app;
      defaultText = lib.literalExpression ''
        if fromSource then herdr-app-nix.packages.''${system}.herdr-app-from-source
        else herdr-app-nix.packages.''${system}.herdr-app
      '';
      description = ''
        The Herdr package. Both defaults include herdr-core: `herdr-app`, `hc`
        and `herdr-core` all land on PATH. Set this for anything else, such
        as `herdr-app-unwrapped` (no core: the app finds or downloads one on
        its own).
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    home.packages = [ cfg.package ];
  };
}
