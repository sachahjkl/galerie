{
  description = "Galerie: image viewer.";

  # The binary cache that the CI fills: nix run and nix develop download what it already built.
  nixConfig = {
    extra-substituters = ["https://cache.froment.software"];
    extra-trusted-public-keys = ["homelab-cache-1:ZaUHSv8slKsAKc9kd0AGI8p1HUjUumfho7ShgUVlnUg="];
  };

  inputs = {
    # The toolkit, at the submodule's commit: a flake fetched from GitHub is a tarball without submodules
    # (gui_toolkit docs/toolbox.md, "The flake's toolkit"; galerietool check holds the two equal). Keeping it as a
    # flake lets us reuse its prebuilt `formula` and `native` (libtrame_native.a) derivations from https://cache.froment.software.
    gui_toolkit = {
      url = "github:sachahjkl/trame/7e015d13ec38b4b402ef8a7a60d50c25f6a52d08";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    nixpkgs.url = "https://flakehub.com/f/NixOS/nixpkgs/0.2605";
    git-hooks = {
      url = "https://flakehub.com/f/cachix/git-hooks.nix/0.1";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = {
    nixpkgs,
    git-hooks,
    gui_toolkit,
    ...
  }: let
    system = "x86_64-linux";
    pkgs = nixpkgs.legacyPackages.${system};
    inherit (pkgs) lib;

    inherit (gui_toolkit.packages.${system}) formula;
    trameNative = gui_toolkit.packages.${system}.native;

    runtime = with pkgs; [
      vulkan-loader
      mesa
      libxkbcommon
      wayland
      libx11
      libxcb
      libxcb-cursor
      fontconfig
      freetype
      dbus
      curl # (trame:http opens libcurl at run time)
    ];

    # APP_VERSION of src/main.fm
    version = let
      line = lib.findFirst (lib.hasPrefix "APP_VERSION ::") "" (lib.splitString "\n" (builtins.readFile ./src/main.fm));
    in
      builtins.head (builtins.match ''APP_VERSION +:: "([^"]+)".*'' line);

    # galerie, built from this tree as a release is: galerietool build release.
    galerie = pkgs.stdenv.mkDerivation {
      pname = "galerie";
      inherit version;
      src = lib.fileset.toSource {
        root = ./.;
        fileset = lib.fileset.difference ./. (lib.fileset.unions [(lib.fileset.maybeMissing ./build) (lib.fileset.maybeMissing ./ext/gui_toolkit)]);
      };
      # (the toolkit from its input, where the submodule goes; trame build_native reuses TRAME_NATIVE_PREBUILT directly)
      postUnpack = ''
        mkdir -p $sourceRoot/ext
        cp -r ${gui_toolkit} $sourceRoot/ext/gui_toolkit
        chmod -R u+w $sourceRoot/ext/gui_toolkit
      '';

      TRAME_NATIVE_PREBUILT = trameNative;

      nativeBuildInputs = [formula pkgs.clang pkgs.lld pkgs.autoPatchelfHook pkgs.copyDesktopItems];
      buildInputs = [pkgs.fontconfig pkgs.freetype pkgs.stdenv.cc.cc.lib];
      # what it opens with dlopen goes in its RUNPATH; the Vulkan driver is the system's
      runtimeDependencies = runtime;
      NIX_ENFORCE_PURITY = 0;

      buildPhase = ''
        runHook preBuild
        mkdir -p build
        formula build --emit-obj \
          --collection trame=ext/gui_toolkit/src \
          --collection vendor=ext/gui_toolkit/vendor \
          tools/galerietool -o build/galerietool.o
        cc -no-pie build/galerietool.o -lm -ldl -lpthread -o build/galerietool
        rm -f build/galerietool.o
        ./build/galerietool build release
        runHook postBuild
      '';

      desktopItems = [
        (pkgs.makeDesktopItem {
          name = "galerie";
          desktopName = "Galerie";
          genericName = "Image Viewer";
          comment = "Image viewer";
          exec = "galerie %f";
          icon = "galerie";
          categories = ["Graphics" "Viewer" "Photography"];
          mimeTypes = ["image/png" "image/jpeg" "image/webp" "image/gif" "image/bmp" "image/svg+xml"];
          keywords = ["image" "picture" "photo" "viewer" "gallery" "slideshow"];
          startupWMClass = "galerie";
        })
      ];

      installPhase = ''
        runHook preInstall
        install -Dm755 build/galerie $out/bin/galerie
        for size in 16 32 64 128 256; do
          install -Dm644 assets/logo_$size.png "$out/share/icons/hicolor/''${size}x''${size}/apps/galerie.png"
        done
        install -Dm644 -t $out/share/doc/galerie LICENSE README.md CHANGELOG.md THIRD-PARTY-NOTICES
        install -Dm644 ext/gui_toolkit/src/lucide/LICENSE.txt $out/share/doc/galerie/LUCIDE-LICENSE.txt
        runHook postInstall
      '';

      meta = {
        description = "Image viewer";
        license = lib.licenses.mit;
        platforms = [system];
        mainProgram = "galerie";
      };
    };

    preCommitCheck = git-hooks.lib.${system}.run {
      package = pkgs.prek;
      src = ./.;
      hooks = {
        alejandra.enable = true;
        deadnix.enable = true;
        statix.enable = true;
      };
    };
  in {
    packages.${system} = {
      inherit galerie formula;
      trame-native = trameNative;
      default = galerie;
    };
    apps.${system}.default = {
      type = "app";
      program = "${galerie}/bin/galerie";
    };
    checks.${system} = {
      pre-commit = preCommitCheck;
      inherit galerie;
    };
    formatter.${system} = pkgs.alejandra;

    devShells.${system}.default = pkgs.mkShell {
      packages = [formula] ++ (with pkgs; [clang lld libwebp]) ++ preCommitCheck.enabledPackages;
      buildInputs = [pkgs.fontconfig];
      shellHook =
        preCommitCheck.shellHook
        + ''
          export TRAME_NATIVE_PREBUILT=${trameNative}
          export LD_LIBRARY_PATH=${lib.makeLibraryPath runtime}
          export TRAME_TEST_LAVAPIPE=${pkgs.mesa}/share/vulkan/icd.d/lvp_icd.x86_64.json
        '';
    };
  };
}
