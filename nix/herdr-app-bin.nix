# herdr-app from upstream's release: their binary, patched for Nix.
{
  lib,
  stdenv,
  fetchurl,
  callPackage,
  autoPatchelfHook,
  makeWrapper,
  copyDesktopItems,
  libxcb,
  libxkbcommon,
  # The core the app runs. null: the app finds or downloads one itself.
  herdr-core ? null,
}:

let
  common = callPackage ./common.nix { };
  inherit (common) runtimeLibs;
  sources = (lib.importJSON ./sources.json).herdr-app;
  target =
    {
      x86_64-linux = "linux-x86_64";
      aarch64-linux = "linux-aarch64";
    }
    .${stdenv.hostPlatform.system} or (throw "herdr-app: no release for ${stdenv.hostPlatform.system}");
in
stdenv.mkDerivation {
  pname = "herdr-app";
  inherit (sources) version;

  src = fetchurl { inherit (sources.targets.${target}) url sha256; };

  nativeBuildInputs = [
    autoPatchelfHook
    makeWrapper
    copyDesktopItems
  ];

  # What the binary links (the rest it dlopens: runtimeLibs).
  buildInputs = [
    stdenv.cc.cc.lib # libgcc_s
    libxcb
    libxkbcommon
  ];

  dontConfigure = true;
  dontBuild = true;

  installPhase = ''
    runHook preInstall
    install -Dm755 herdr-app $out/bin/herdr-app
    install -Dm644 herdr-app.svg $out/share/icons/hicolor/scalable/apps/herdr-app.svg
    install -Dm644 -t $out/share/licenses/herdr-app LICENSE THIRD-PARTY-NOTICES
    runHook postInstall
  '';

  desktopItems = [ common.desktopItem ];

  # autoPatchelfHook puts these on the RPATH too (it would replace one added
  # in postFixup).
  runtimeDependencies = runtimeLibs;

  postFixup = common.finishApp {
    inherit runtimeLibs herdr-core;
    addRpath = false;
  };

  passthru = { inherit runtimeLibs herdr-core; };

  meta = {
    description = "Native desktop client of herdr-core: terminals and coding agents that keep running (upstream release)";
    homepage = "https://github.com/herdrdev/herdr-app";
    license = lib.licenses.asl20;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    mainProgram = "herdr-app";
    platforms = [
      "x86_64-linux"
      "aarch64-linux"
    ];
  };
}
