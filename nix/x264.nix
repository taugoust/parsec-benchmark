{ pkgs, muslPkgs, arch, flags, targetTriple, suffix ? "-serial-static-musl" }:
let
  lib = pkgs.lib;
  stdenv = muslPkgs.stdenv;
  compiler = stdenv.cc;
  appSrc = ../pkgs/apps/x264/src;
  args = [ "--quiet" "--qp" "20" "--partitions" "b8x8,i4x4" "--ref" "5" "--direct" "auto" "--b-pyramid" "--weightb" "--mixed-refs" "--no-fast-pskip" "--me" "umh" "--subme" "7" "--analyse" "b8x8,i4x4" "--threads" "1" "-o" "eledream.264" "eledream_64x36_3.y4m" ];
  cflags = flags ++ [ "-O2" "-g" "-fno-PIE" "-fno-aggressive-loop-optimizations" "-ffp-contract=off" ];
  inputArchive = "pkgs/apps/x264/inputs/input_simdev.tar";
  inputArchiveHash = "cfd4b525bec3f0cd4a4705199bcbe04ae22b7f55dba05b7d8ce88896624d60d0";
in
stdenv.mkDerivation {
  pname = "parsec-x264-${arch}-musl-static-serial";
  version = "3.0";
  dontUnpack = true;
  dontConfigure = true;
  dontStrip = true;
  dontPatchELF = true;
  dontFixup = true;
  nativeBuildInputs = [ pkgs.python3 pkgs.gnumake pkgs.gnu-config ];

  buildPhase = ''
    runHook preBuild
    cp -R ${appSrc} source-tree && chmod -R u+w source-tree
    cd source-tree
    cp ${pkgs.gnu-config}/config.guess config.guess
    cp ${pkgs.gnu-config}/config.sub config.sub
    chmod +x config.guess config.sub
    export CC=${compiler}/bin/${compiler.targetPrefix}gcc
    export CFLAGS="${lib.concatStringsSep " " cflags} -static -I."
    export LDFLAGS="-static -no-pie -lm -lpthread"
    sh ./configure --host=${targetTriple} --disable-asm --disable-pthread
    # Keep configure's ABI/system defines; do not override Makefile CFLAGS.
    make -j$NIX_BUILD_CORES CC="$CC"
    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall
    mkdir -p "$out/bin"
    install -m755 "$PWD/x264" "$out/bin/x264${suffix}"
    cat > "$out/manifest.json" <<'JSON'
    ${builtins.toJSON {
      schema = 1;
      suite = "parsec";
      implementation = "parsec-3.0";
      benchmark = "x264";
      version = "3.0";
      mode = "serial";
      threading = "serial";
      binary = "bin/x264${suffix}";
      inherit args;
      input_class = "simdev";
      input_files = [ "eledream_64x36_3.y4m" ];
      input_data = { "eledream_64x36_3.y4m" = "x264/simdev/eledream_64x36_3.y4m"; };
      input_archive = { path = inputArchive; sha256 = inputArchiveHash; };
      input_archive_test = { path = "pkgs/apps/x264/inputs/input_test.tar"; sha256 = "50743ceaa0acba3a096c730f6f4c1321603ee1ef804b5983c975db3ab2c2bc57"; };
      output_files = [ "eledream.264" ];
      source_dir = "pkgs/apps/x264/src";
      sources = [ "x264.c" "encoder/encoder.c" ];
      language = "c";
      source_patched = true;
      optimization = "-O2";
      inherit cflags;
      ldflags = [ "-static" "-no-pie" ];
      libs = [ "-lm" "-lpthread" ];
      target_triple = targetTriple;
      libc = "musl";
      static = true;
      non_pie = true;
      note = "Wall-clock fps omitted from final CLI statistics. --quiet suppresses progress timing. Generic-C x264 with assembly disabled and the upstream gcc-serial --disable-pthread configuration. -fno-aggressive-loop-optimizations is an O2 compatibility candidate after upstream O2 CQM cleanup crashes; numerical output correctness is unverified and no performance claim is made.";
    }}
    JSON
    runHook postInstall
  '';

  passthru = {
    benchmark = "x264";
    inherit args;
    inherit inputArchive;
    inputArchiveSha256 = inputArchiveHash;
  };

  meta = {
    description = "PARSEC 3.0 x264 static musl serial build (${targetTriple})";
    platforms = lib.platforms.linux;
  };
}
