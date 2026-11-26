{ pkgs, muslPkgs, arch, flags, targetTriple, suffix ? "-serial-static-musl" }:
let
  lib = pkgs.lib;
  stdenv = muslPkgs.stdenv;
  args = [ "-timing" "-threads" "1" ];
  src = ../pkgs/apps/facesim/src;
  baseCflags = flags ++ [ "-O2" "-g" "-fno-PIE" "-ffp-contract=off" "-fexceptions" "-std=gnu++98" "-fpermissive" ];
  cflags = baseCflags ++ [ "-DNEW_SERIAL_IMPLEMENTATIOM" ];
  manifest = {
    schema = 1;
    suite = "parsec";
    implementation = "parsec-3.0";
    benchmark = "facesim";
    version = "3.0";
    mode = "serial";
    threading = "serial";
    binary = "bin/facesim${suffix}";
    inherit args;
    input_class = "unavailable (requires external Face_Data dataset)";
    input_files = [ ];
    input_data = { };
    input_archive = null;
    output_files = [ ];
    source_dir = "pkgs/apps/facesim/src";
    sources = [ "Benchmarks/facesim/main.cpp" ];
    language = "c++";
    source_patched = true;
    optimization = "-O2";
    inherit cflags;
    ldflags = [ "-static" "-no-pie" ];
    libs = [ ];
    target_triple = targetTriple;
    libc = "musl";
    static = true;
    non_pie = true;
    note = "Upstream gcc-serial configuration: version=serial defines NEW_SERIAL_IMPLEMENTATIOM, which selects serial code paths; ENABLE_PTHREADS is unset and the CLI uses -threads 1. Build-time compatibility correction removes invalid A.x33/B.x33 terms from DIAGONAL_MATRIX_2X2::Inner_Product (2x2 matrices only have x11/x22); no threading behavior is patched. Execution requires external Face_Data/Eftychis_840k assets absent from this fork, so this is a binary-only artifact.";
  };
in stdenv.mkDerivation {
  pname = "parsec-facesim-${arch}-musl-static-serial";
  version = "3.0";
  src = lib.fileset.toSource { root = ../.; fileset = src; };
  nativeBuildInputs = [ pkgs.gnumake pkgs.coreutils pkgs.binutils ];
  dontConfigure = true;
  dontStrip = true;
  dontPatchELF = true;
  dontFixup = true;
  enableParallelBuilding = true;
  buildPhase = ''
    runHook preBuild
    (
    cp -R pkgs/apps/facesim/src facesim-src
    chmod -R u+w facesim-src
    cd facesim-src
    substituteInPlace Public_Library/Matrices_And_Vectors/DIAGONAL_MATRIX_2X2.h --replace-fail 'return A.x11 * B.x11 + A.x22 * B.x22 + A.x33 * B.x33;' 'return A.x11 * B.x11 + A.x22 * B.x22;'
    export CXX=${stdenv.cc.targetPrefix}g++
    export CC=${stdenv.cc.targetPrefix}gcc
    export CXXFLAGS="${lib.concatStringsSep " " baseCflags}"
    export CFLAGS="${lib.concatStringsSep " " baseCflags}"
    make all \
      PHYSBAM="$PWD" version=serial \
      LINK_FLAGS="-static -no-pie -lm -L$PWD/lib $PWD/TaskQ/lib/taskQ.o" \
      HAVE_OPENGL=no HAVE_FLTK=no HAVE_LIBJPEG=no HAVE_FFTW=no HAVE_OPENEXR=no HAVE_COMPRESSION=no
    )
    runHook postBuild
  '';
  installPhase = ''
    runHook preInstall
    mkdir -p "$out/bin"
    install -m755 facesim-src/Benchmarks/facesim/facesim "$out/bin/facesim${suffix}"
    if ${pkgs.binutils}/bin/readelf -l "$out/bin/facesim${suffix}" | grep -q INTERP; then
      echo "facesim unexpectedly has a dynamic interpreter" >&2
      exit 1
    fi
    cat > "$out/manifest.json" <<'JSON'
    ${builtins.toJSON manifest}
    JSON
    runHook postInstall
  '';
  passthru = { benchmark = "facesim"; inherit args manifest; inputArchive = null; inputArchiveSha256 = null; };
  meta = { description = "PARSEC 3.0 Facesim static musl serial build (${targetTriple})"; platforms = lib.platforms.linux; };
}
