{ pkgs, muslPkgs, arch, flags, targetTriple, suffix ? "-serial-static-musl" }:
let
  lib = pkgs.lib;
  stdenv = muslPkgs.stdenv;
  compiler = stdenv.cc;
  appSrc = ../pkgs/apps/bodytrack/src;
  args = [ "sequenceB_1" "4" "1" "100" "3" "0" "1" ];
  cflags = flags ++ [ "-O2" "-g" "-fno-PIE" "-ffp-contract=off" "-std=gnu++98" ];
  inputArchive = "pkgs/apps/bodytrack/inputs/input_simdev.tar";
  inputArchiveHash = "45345f312c38d0d263bfbcf8b9b7ebae63bbeef6a3bbfbb044221e0b1e1922ab";
in
stdenv.mkDerivation {
  pname = "parsec-bodytrack-${arch}-musl-static-serial";
  version = "3.0";
  dontUnpack = true;
  dontConfigure = true;
  dontStrip = true;
  dontPatchELF = true;
  dontFixup = true;
  nativeBuildInputs = [ pkgs.python3 pkgs.gnumake pkgs.gnu-config pkgs.binutils ];

  buildPhase = ''
    runHook preBuild
    cp -R ${appSrc} source-tree && chmod -R u+w source-tree
    cd source-tree
    cp ${pkgs.gnu-config}/config.guess config.guess
    cp ${pkgs.gnu-config}/config.sub config.sub
    sh ./configure --build=${pkgs.stdenv.buildPlatform.config} --host=${targetTriple} --disable-openmp --disable-tbb --disable-threads CPPFLAGS="-I$PWD/FlexImageLib -I$PWD/TrackingBenchmark" CXXFLAGS="${lib.concatStringsSep " " cflags} -fpermissive -pthread" LDFLAGS="-static -no-pie -pthread"
    make -j$NIX_BUILD_CORES LDFLAGS="-all-static -static -no-pie -pthread"
    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall
    mkdir -p "$out/bin"
    install -m755 "$PWD/TrackingBenchmark/bodytrack" "$out/bin/bodytrack${suffix}"
    if ${pkgs.binutils}/bin/readelf -l "$out/bin/bodytrack${suffix}" | grep -q INTERP; then
      echo "bodytrack unexpectedly has a dynamic interpreter" >&2
      exit 1
    fi
    cat > "$out/manifest.json" <<'JSON'
    ${builtins.toJSON {
      schema = 1;
      suite = "parsec";
      implementation = "parsec-3.0";
      benchmark = "bodytrack";
      version = "3.0";
      mode = "serial";
      threading = "serial";
      binary = "bin/bodytrack${suffix}";
      inherit args;
      input_class = "simdev";
      input_files = [
        "sequenceB_1/BodyShapeParameters.txt"
        "sequenceB_1/CALIB/Camera1.cal"
        "sequenceB_1/CALIB/Camera2.cal"
        "sequenceB_1/CALIB/Camera3.cal"
        "sequenceB_1/CALIB/Camera4.cal"
        "sequenceB_1/CAM1/image0000.bmp"
        "sequenceB_1/CAM2/image0000.bmp"
        "sequenceB_1/CAM3/image0000.bmp"
        "sequenceB_1/CAM4/image0000.bmp"
        "sequenceB_1/FG1/image0000.bmp"
        "sequenceB_1/FG2/image0000.bmp"
        "sequenceB_1/FG3/image0000.bmp"
        "sequenceB_1/FG4/image0000.bmp"
        "sequenceB_1/InitialPose.txt"
        "sequenceB_1/PoseParameters.txt"
      ];
      input_data = {
        "sequenceB_1/BodyShapeParameters.txt" = "bodytrack/simdev/sequenceB_1/BodyShapeParameters.txt";
        "sequenceB_1/CALIB/Camera1.cal" = "bodytrack/simdev/sequenceB_1/CALIB/Camera1.cal";
        "sequenceB_1/CALIB/Camera2.cal" = "bodytrack/simdev/sequenceB_1/CALIB/Camera2.cal";
        "sequenceB_1/CALIB/Camera3.cal" = "bodytrack/simdev/sequenceB_1/CALIB/Camera3.cal";
        "sequenceB_1/CALIB/Camera4.cal" = "bodytrack/simdev/sequenceB_1/CALIB/Camera4.cal";
        "sequenceB_1/CAM1/image0000.bmp" = "bodytrack/simdev/sequenceB_1/CAM1/image0000.bmp";
        "sequenceB_1/CAM2/image0000.bmp" = "bodytrack/simdev/sequenceB_1/CAM2/image0000.bmp";
        "sequenceB_1/CAM3/image0000.bmp" = "bodytrack/simdev/sequenceB_1/CAM3/image0000.bmp";
        "sequenceB_1/CAM4/image0000.bmp" = "bodytrack/simdev/sequenceB_1/CAM4/image0000.bmp";
        "sequenceB_1/FG1/image0000.bmp" = "bodytrack/simdev/sequenceB_1/FG1/image0000.bmp";
        "sequenceB_1/FG2/image0000.bmp" = "bodytrack/simdev/sequenceB_1/FG2/image0000.bmp";
        "sequenceB_1/FG3/image0000.bmp" = "bodytrack/simdev/sequenceB_1/FG3/image0000.bmp";
        "sequenceB_1/FG4/image0000.bmp" = "bodytrack/simdev/sequenceB_1/FG4/image0000.bmp";
        "sequenceB_1/InitialPose.txt" = "bodytrack/simdev/sequenceB_1/InitialPose.txt";
        "sequenceB_1/PoseParameters.txt" = "bodytrack/simdev/sequenceB_1/PoseParameters.txt";
      };
      input_archive = { path = inputArchive; sha256 = inputArchiveHash; };
      input_archive_test = { path = "pkgs/apps/bodytrack/inputs/input_test.tar"; sha256 = "45345f312c38d0d263bfbcf8b9b7ebae63bbeef6a3bbfbb044221e0b1e1922ab"; };
      output_files = [ "sequenceB_1/poses.txt" "sequenceB_1/Result0000.bmp" ];
      source_dir = "pkgs/apps/bodytrack/src";
      sources = [ "TrackingBenchmark/main.cpp" ];
      language = "c++";
      source_patched = false;
      optimization = "-O2";
      inherit cflags;
      ldflags = [ "-static" "-no-pie" ];
      libs = [ "-pthread" ];
      target_triple = targetTriple;
      libc = "musl";
      static = true;
      non_pie = true;
      note = "Upstream bodytrack gcc-serial configuration; OpenMP, TBB and worker threads disabled. Harness maps argv sequenceB_1 to . and maps input paths while preserving the sequenceB_1 prefix in the manifest.";
    }}
    JSON
    runHook postInstall
  '';

  passthru = {
    benchmark = "bodytrack";
    inherit args;
    inherit inputArchive;
    inputArchiveSha256 = inputArchiveHash;
  };

  meta = {
    description = "PARSEC 3.0 bodytrack static musl gcc-serial build (${targetTriple})";
    platforms = lib.platforms.linux;
  };
}
