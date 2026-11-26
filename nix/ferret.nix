{ pkgs, muslPkgs, arch, flags, targetTriple, suffix ? "-serial-static-musl" }:
let
  lib = pkgs.lib;
  stdenv = muslPkgs.stdenv;
  gslStatic = muslPkgs.gsl.overrideAttrs (old: {
    configureFlags = (old.configureFlags or [ ]) ++ [ "--disable-shared" "--enable-static" ];
  });
  jpegStatic = muslPkgs.libjpeg.overrideAttrs (old: {
    cmakeFlags = (old.cmakeFlags or [ ]) ++ [ "-DENABLE_SHARED=OFF" "-DENABLE_STATIC=ON" ];
  });
  args = [ "corel" "lsh" "queries" "5" "5" "1" "output.txt" ];
  inputFiles = [
    "corel/__cass.env" "corel/corel.raw" "corel/lsh.lsh" "corel/map_corel.map"
    "queries/bay.jpg" "queries/cable-2.jpg" "queries/canyon.jpg" "queries/figs.jpg"
  ];
  simdevHash = "f821396e6685cf454b8710e10fc4d3f7ddee74dbfa24bb68cf1c4c33c1d17883";
  testHash = "197f8146b1abd0eb2165a1c91764780f947a20c536724f384314e2f006af65f4";
  src = ../pkgs/apps/ferret/src;
  cflags = flags ++ [ "-O2" "-g" "-fno-PIE" "-ffp-contract=off" "-std=gnu89" ];
  manifest = {
    schema = 1;
    suite = "parsec";
    implementation = "parsec-3.0";
    benchmark = "ferret";
    version = "3.0";
    mode = "serial";
    threading = "serial";
    binary = "bin/ferret${suffix}";
    inherit args;
    input_files = inputFiles;
    input_data = lib.listToAttrs (map (file: lib.nameValuePair file "ferret/simdev/${file}") inputFiles);
    input_class = "simdev";
    input_archive = { path = "pkgs/apps/ferret/inputs/input_simdev.tar"; sha256 = simdevHash; };
    input_archive_test = { path = "pkgs/apps/ferret/inputs/input_test.tar"; sha256 = testHash; };
    output_files = [ "output.txt" ];
    source_dir = "pkgs/apps/ferret/src";
    sources = [ "benchmark/ferret-serial.c" "src/*.c" "src/lsh/*.c" "image/*.c" ];
    language = "c";
    source_patched = false;
    optimization = "-O2";
    inherit cflags;
    ldflags = [ "-static" "-no-pie" ];
    libs = [ "libcass" "gsl" "gslcblas" "jpeg" "m" "rt" ];
    target_triple = targetTriple;
    libc = "musl";
    static = true;
    non_pie = true;
    note = "Upstream gcc-serial selects benchmark/ferret-serial.c, which rejects NTHREAD != 1. Corel and query archive paths remain nested, matching argv directory contracts; no pthread creation workaround.";
  };
in stdenv.mkDerivation {
  pname = "parsec-ferret-${arch}-musl-static-serial";
  version = "3.0";
  src = lib.fileset.toSource { root = ../.; fileset = src; };
  nativeBuildInputs = [ pkgs.gnumake pkgs.coreutils pkgs.binutils ];
  buildInputs = [ gslStatic.out gslStatic.dev jpegStatic.out jpegStatic.dev ];
  dontConfigure = true;
  dontStrip = true;
  dontPatchELF = true;
  dontFixup = true;
  enableParallelBuilding = false;
  buildPhase = ''
    runHook preBuild
    (
    cd pkgs/apps/ferret/src
    export CC=${stdenv.cc.targetPrefix}gcc
    export CXX=${stdenv.cc.targetPrefix}g++
    export CFLAGS="${lib.concatStringsSep " " cflags} -I$PWD/include"
    export CXXFLAGS="$CFLAGS -std=gnu++98"
    export LDFLAGS="-static -no-pie -L$PWD/parsec/lib"
    make dirs
    make lib
    make "$PWD/parsec/lib/libcassimage.a"
    make benchmark version=serial
    )
    runHook postBuild
  '';
  installPhase = ''
    runHook preInstall
    mkdir -p "$out/bin"
    install -m755 pkgs/apps/ferret/src/parsec/bin/ferret-serial "$out/bin/ferret${suffix}"
    if ${pkgs.binutils}/bin/readelf -l "$out/bin/ferret${suffix}" | grep -q INTERP; then
      echo "ferret unexpectedly has a dynamic interpreter" >&2
      exit 1
    fi
    cat > "$out/manifest.json" <<'JSON'
    ${builtins.toJSON manifest}
    JSON
    runHook postInstall
  '';
  passthru = { benchmark = "ferret"; inherit args inputFiles manifest; inputArchive = "pkgs/apps/ferret/inputs/input_simdev.tar"; inputArchiveSha256 = simdevHash; };
  meta = { description = "PARSEC 3.0 Ferret static musl serial build (${targetTriple})"; platforms = lib.platforms.linux; };
}
