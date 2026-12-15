# herdr-core from upstream's release (a static binary: nothing to patch).
{
  lib,
  stdenvNoCC,
  fetchurl,
}:

let
  sources = (lib.importJSON ./sources.json).herdr-core;
  target =
    {
      x86_64-linux = "linux-x86_64";
      aarch64-linux = "linux-aarch64";
    }
    .${stdenvNoCC.hostPlatform.system}
      or (throw "herdr-core: no release for ${stdenvNoCC.hostPlatform.system}");
in
stdenvNoCC.mkDerivation {
  pname = "herdr-core";
  inherit (sources) version;

  src = fetchurl { inherit (sources.targets.${target}) url sha256; };
  sourceRoot = ".";

  dontConfigure = true;
  dontBuild = true;
  dontStrip = true;

  installPhase = ''
    runHook preInstall
    install -Dm755 herdr-core $out/bin/herdr-core
    # Its own installer puts `hc` beside herdr-core; both names are the CLI.
    ln -s herdr-core $out/bin/hc
    install -Dm644 -t $out/share/licenses/herdr-core LICENSE THIRD-PARTY-NOTICES
    runHook postInstall
  '';

  doInstallCheck = true;
  installCheckPhase = ''
    $out/bin/hc --version | grep -q '^hc ${sources.version}'
  '';

  meta = {
    description = "herdr-core (hc): runs terminals and coding agents that keep running, for Herdr (upstream release)";
    homepage = "https://github.com/herdrdev/herdr-core";
    license = lib.licenses.asl20;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    mainProgram = "hc";
    platforms = [
      "x86_64-linux"
      "aarch64-linux"
    ];
  };
}
