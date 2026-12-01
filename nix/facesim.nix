{ pkgs, muslPkgs, arch, flags, targetTriple, suffix ? "-serial-static-musl" }:
let
  lib = pkgs.lib;
  stdenv = muslPkgs.stdenv;
  args = [ "-timing" "-threads" "1" ];
  inputs = import ./facesim-inputs.nix { inherit pkgs; };
  src = ../pkgs/apps/facesim/src;
  baseCflags = flags ++ [
    "-O2" "-g" "-fno-PIE" "-ffp-contract=off" "-fexceptions" "-std=gnu++98" "-fpermissive"
  ];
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
    input_class = "simsmall";
    input_files = inputs.files;
    input_data = lib.genAttrs inputs.files (file: "facesim/simsmall/${file}");
    input_archive = {
      path = "parsec-3.0/pkgs/apps/facesim/inputs/input_simsmall.tar";
      sha256 = inputs.archiveSha256;
      source = inputs.archive.url;
    };
    output_files = [
      "log.txt" "controls.1" "last_frame"
      "deformable_object_1_particle_class_state.1"
      "deformable_object_1_particle_mass.1" "deformable_object_1_position.1"
      "rigid_bodies.1" "rigid_body_active_ids.1" "rigid_body_names" "rigid_body_key"
      "rigid_body_implicit_surface_active_ids.1" "rigid_body_implicit_surface_key"
      "rigid_body_triangulated_surface_active_ids.1"
      "rigid_body_triangulated_surface_1.tri" "rigid_body_triangulated_surface_2.tri"
      "rigid_body_implicit_surface_1.phi" "rigid_body_implicit_surface_2.phi"
    ];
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
    note = "Upstream gcc-serial defines NEW_SERIAL_IMPLEMENTATIOM with ENABLE_PTHREADS unset. "
      + "The 2x2 inner product correction only removes invalid x33 terms. "
      + "Official simsmall assets come from verified mirrors. Outputs are written in cwd. "
      + "LOG_ENTRY elapsed times are fixed to zero, without altering simulation timesteps.";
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
    substituteInPlace Public_Library/Matrices_And_Vectors/DIAGONAL_MATRIX_2X2.h \
      --replace-fail 'return A.x11 * B.x11 + A.x22 * B.x22 + A.x33 * B.x33;' \
                     'return A.x11 * B.x11 + A.x22 * B.x22;'
    substituteInPlace Benchmarks/facesim/Storytelling/STORYTELLING_EXAMPLE.h \
      --replace-fail 'output_directory = "Storytelling/output";' 'output_directory = ".";'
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
  passthru = {
    benchmark = "facesim";
    inherit args manifest;
    inputArchive = inputs.archive;
    inputArchiveSha256 = inputs.archiveSha256;
  };
  meta = {
    description = "PARSEC 3.0 Facesim static musl serial build (${targetTriple})";
    platforms = lib.platforms.linux;
  };
}
