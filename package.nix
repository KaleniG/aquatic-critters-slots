{ lib
, stdenv
, fetchurl
, makeWrapper
, makeDesktopItem
, copyDesktopItems
, qemu_kvm
, libarchive
, cpio
, coreutils
, diffutils
, e2fsprogs
, findutils
, gnugrep
, gnused
, libnotify
, util-linux
, zenity
  # Where the game and its progress are kept, e.g. "$HOME/Games/AquaticCrittersSlots".
  # null: ~/.local/share/aquatic-critters-slots
, gameFolder ? null
}:

let
  # A free Android for PCs. Version 7.1, the newest one there is for 32-bit
  # processors: the game has no 64-bit code.
  android = fetchurl {
    url = "https://downloads.sourceforge.net/project/android-x86/Release%207.1/android-x86-7.1-r5-k419.iso";
    name = "android-x86-7.1-r5-k419.iso";
    hash = "sha256-zBGDpWYUa1c69LbMSmbIcOngrssYuqAYNFYBNFC2Htg=";
  };

  wrapperArgs = [
    "--set" "AQUATICCRITTERSSLOTS_PACKAGED" "1"
    "--prefix" "PATH" ":" (lib.makeBinPath [ qemu_kvm coreutils diffutils e2fsprogs findutils gnugrep gnused libnotify util-linux zenity ])
  ] ++ lib.optionals (gameFolder != null) [
    # Double quotes, so that $HOME in it works.
    "--run" ''export AQUATICCRITTERSSLOTS_DIR="''${AQUATICCRITTERSSLOTS_DIR:-${gameFolder}}"''
  ];
in
stdenv.mkDerivation {
  pname = "aquatic-critters-slots";
  version = "1.0.0";

  src = lib.fileset.toSource {
    root = ./.;
    fileset = lib.fileset.unions [ ./aquatic-critters-slots ./icon.png ./android ];
  };

  nativeBuildInputs = [ makeWrapper copyDesktopItems libarchive cpio ];
  # Nix would note the folder of this package in the library for Android. Then the prepared start,
  # which only fits exactly this Android, would be lost with every new icon.
  env.NIX_NO_SELF_RPATH = true;
  hardeningDisable = [ "all" ]; # controls.c has no C library to go with it
  dontConfigure = true;

  desktopItems = [
    (makeDesktopItem {
      name = "aquatic-critters-slots";
      desktopName = "Aquatic Critters Slots";
      comment = "A slot machine under the sea";
      exec = "aquatic-critters-slots choose";
      icon = "aquatic-critters-slots";
      categories = [ "Game" ];
      startupWMClass = "qemu";
      actions.full = { name = "Play in Full Screen"; exec = "aquatic-critters-slots play"; };
      actions.window = { name = "Play in a Small Window"; exec = "aquatic-critters-slots window"; };
    })
  ];

  buildPhase = ''
    runHook preBuild
    mkdir system
    bsdtar -xf ${android} -C system kernel initrd.img
    chmod u+w system/*
    mv system/initrd.img system/initrd-android.img
    CC=$CC TIME=1 bash android/build.sh system
    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall
    install -Dm755 aquatic-critters-slots $out/bin/aquatic-critters-slots
    install -Dm644 icon.png $out/share/icons/hicolor/256x256/apps/aquatic-critters-slots.png
    system=$out/share/aquatic-critters-slots
    install -Dm644 -t $system system/kernel system/initrd.img
    install -Dm755 -t $system system/gamepad system/window.so
    ln -s ${android} $system/android.iso
    runHook postInstall
  '';

  postFixup = ''
    wrapProgram $out/bin/aquatic-critters-slots --set AQUATICCRITTERSSLOTS_SYSTEM $out/share/aquatic-critters-slots ${lib.escapeShellArgs wrapperArgs}
  '';

  meta = {
    description = "Plays the Android game Aquatic Critters Slots on a PC, with keyboard, mouse or gamepad; the game itself is not included";
    homepage = "https://github.com/KaleniG/aquatic-critters-slots";
    license = lib.licenses.mit;
    mainProgram = "aquatic-critters-slots";
    platforms = [ "x86_64-linux" ];
  };
}
