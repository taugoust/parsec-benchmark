# Build the upstream rtview render loop with its memory framebuffer only.
{ pkgs, muslPkgs, arch, flags, targetTriple, suffix ? "-serial-static-musl" }:
let
  lib = pkgs.lib;
  stdenv = muslPkgs.stdenv;
  args = [ "bunny.obj" "-automove" "-nthreads" "1" "-frames" "1" "-res" "16" "16" ];
  sseRevision = "2272251cc3ad9cba8b8c47c4065811cfb396b802";
  sseHeader = pkgs.fetchurl {
    url = "https://raw.githubusercontent.com/DLTcollab/sse2neon/${sseRevision}/sse2neon.h";
    hash = "sha256-ky5BMXzDJYRiVmldKqg4Ev9rbQZciZS3OkYe+vHxC8M=";
  };
  cflags = flags ++ [
    "-O2" "-g" "-fno-PIE" "-fno-strict-aliasing" "-std=gnu++14" "-fpermissive"
    "-DPARSEC_HEADLESS"
    "-DSSE2NEON_PRECISE_DIV=1" "-DSSE2NEON_PRECISE_SQRT=1"
    "-DSSE2NEON_PRECISE_MINMAX=1"
  ];
  sources = [
    "MiniView/rtview.cxx" "RTTL/common/MapOptions.cxx" "RTTL/common/RTThread.cxx"
    "RTTL/API/ISG.cxx" "RTTL/BVH/BVH.cxx" "RTTL/BVH/Builder/Builder.cxx"
    "RTTL/BVH/Builder/Sweep.cxx" "RTTL/BVH/Builder/BinnedAllDims.cxx"
    "RTTL/BVH/Builder/BinnedAllDimsSaveSpace.cxx" "RTTL/BVH/Builder/OnDemandBuilder.cxx"
    "LRT/Init.cxx" "LRT/FrameBuffer.cxx" "LRT/render.cxx"
  ];
  manifest = {
    schema = 1;
    suite = "parsec";
    implementation = "parsec-3.0";
    benchmark = "raytrace";
    version = "3.0";
    mode = "serial";
    threading = "serial";
    binary = "bin/raytrace${suffix}";
    inherit args cflags sources;
    target_triple = targetTriple;
    upstream_run_args = "bunny.obj -automove -nthreads \${NTHREADS} -frames 1 -res 16 16";
    input_class = "simdev";
    input_files = [ "bunny.obj" ];
    input_data = { "bunny.obj" = "raytrace/simdev/bunny.obj"; };
    input_archive = {
      path = "pkgs/apps/raytrace/inputs/input_simdev.tar";
      sha256 = "c814ad9f4f2742151e8fa4d9b0124eda5c46f7e26fd3e8b32137c26c3675217d";
    };
    output_files = [ ];
    source_dir = "pkgs/apps/raytrace/src";
    language = "c++";
    source_patched = true;
    optimization = "-O2";
    ldflags = [ "-static" "-no-pie" ];
    libs = [ "-lm" "-pthread" ];
    libc = "musl";
    static = true;
    non_pie = true;
    sse2neon_revision = lib.optionalString (arch == "aarch64") sseRevision;
    note = "Headless rtview uses upstream memory framebuffer and -nthreads 1 render path.";
  };
in stdenv.mkDerivation {
  pname = "parsec-raytrace-${arch}-musl-static-serial";
  version = "3.0";
  src = ../pkgs/apps/raytrace/src;
  nativeBuildInputs = [ pkgs.coreutils ];
  dontConfigure = true;
  dontStrip = true;
  dontPatchELF = true;
  dontFixup = true;
  buildPhase = ''
    runHook preBuild
    mkdir -p include
    ${lib.optionalString (arch == "aarch64") ''cp ${sseHeader} include/sse2neon.h''}
    ${lib.concatMapStringsSep "\n" (source: ''
      ${stdenv.cc.targetPrefix}g++ ${lib.concatStringsSep " " cflags} \
        -I. -Iinclude -c ${source} -o ${builtins.baseNameOf source}.o
    '') sources}
    ${stdenv.cc.targetPrefix}g++ -static -no-pie *.o -lm -pthread -o raytrace
    runHook postBuild
  '';
  installPhase = ''
    mkdir -p "$out/bin"
    install -m755 raytrace "$out/bin/raytrace${suffix}"
    cat > "$out/manifest.json" <<'JSON'
    ${builtins.toJSON manifest}
    JSON
  '';
  passthru = { benchmark = "raytrace"; inherit args manifest; };
}
