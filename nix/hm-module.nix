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
in
{
  options.programs.herdr-app = {
    enable = lib.mkEnableOption "Herdr, the desktop app for terminals and coding agents that keep running (includes herdr-core, `hc`)";

    package = lib.mkOption {
      type = lib.types.package;
      default = self.packages.${pkgs.stdenv.hostPlatform.system}.herdr-app;
      defaultText = lib.literalExpression "herdr-app-nix.packages.\${pkgs.stdenv.hostPlatform.system}.herdr-app";
      description = ''
        The Herdr package. The default includes herdr-core: `herdr-app`, `hc`
        and `herdr-core` all land on PATH. Use `herdr-app-unwrapped` to let the
        app find or download a core on its own.
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    home.packages = [ cfg.package ];
  };
}
