{
  description = "PARSEC 3.0 benchmark binaries for native builds and static-musl x86_64/aarch64 guests";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";

  outputs = { self, nixpkgs }:
    let
      systems = [ "x86_64-linux" "aarch64-linux" "riscv64-linux" ];
      forAllSystems = f:
        nixpkgs.lib.genAttrs systems (system:
          f (import nixpkgs { inherit system; }) system);
    in
    {
      packages = forAllSystems (pkgs: system:
        let
          lib = pkgs.lib;

          # One entry per benchmark. Every benchmark is built as its serial
          # (non-threaded) PARSEC variant; `threading` records that choice.
          benchmarks = [
            {
              benchmark = "blackscholes"; dir = "apps/blackscholes"; lang = "c";
              sources = [ "blackscholes.c" ];
              defines = [ "-DNCO=4" ];
              libs = [ "-lm" ];
              args = [ "1" "in_16.txt" "prices.txt" ];
              inputFiles = [ "in_16.txt" ];
              outputFiles = [ "prices.txt" ];
              upstreamRunArgs = "\${NTHREADS} in_16.txt prices.txt";
            }
            {
              benchmark = "swaptions"; dir = "apps/swaptions"; lang = "c++";
              sources = [ "CumNormalInv.cpp" "MaxFunction.cpp" "RanUnif.cpp" "nr_routines.c" "icdf.cpp"
                          "HJM_SimPath_Forward_Blocking.cpp" "HJM.cpp" "HJM_Swaption_Blocking.cpp"
                          "HJM_Securities.cpp" ];
              defines = [ ];
              libs = [ "-lm" ];
              # Round simdev's 50 trials up to complete BLOCK_SIZE=16 batches.
              # The upstream loop otherwise accumulates 64 but divides by 50.
              args = [ "-ns" "3" "-sm" "64" "-nt" "1" ];
              inputFiles = [ ];
              outputFiles = [ ];
              upstreamRunArgs = "-ns 3 -sm 50 -nt \${NTHREADS}";
              note = "simdev adjusted to 64 trials (whole batches of 16) to avoid NaN StdError";
            }
            {
              benchmark = "streamcluster"; dir = "kernels/streamcluster"; lang = "c++";
              sources = [ "streamcluster.cpp" ];
              defines = [ ];
              libs = [ "-lm" ];
              args = [ "3" "10" "3" "16" "16" "10" "none" "output.txt" "1" ];
              inputFiles = [ ];
              outputFiles = [ "output.txt" ];
              upstreamRunArgs = "3 10 3 16 16 10 none output.txt \${NTHREADS}";
            }
            {
              benchmark = "canneal"; dir = "kernels/canneal"; lang = "c++";
              sources = [ "annealer_thread.cpp" "rng.cpp" "netlist.cpp" "main.cpp" "netlist_elem.cpp" ];
              defines = [ ];
              libs = [ "-lm" ];
              args = [ "1" "100" "300" "100.nets" "2" ];
              inputFiles = [ "100.nets" ];
              outputFiles = [ ];
              upstreamRunArgs = "\${NTHREADS} 100 300 100.nets 2";
              note = "upstream Makefile appends -O0 -g; the guest flags policy builds -O2 -g";
            }
            {
              benchmark = "fluidanimate"; dir = "apps/fluidanimate"; lang = "c++";
              sources = [ "serial.cpp" "cellpool.cpp" ];
              defines = [ "-D_GNU_SOURCE" "-D_XOPEN_SOURCE=600" "-Wno-invalid-offsetof" ];
              libs = [ "-lm" ];
              args = [ "1" "3" "in_15K.fluid" "out.fluid" ];
              inputFiles = [ "in_15K.fluid" ];
              outputFiles = [ "out.fluid" ];
              upstreamRunArgs = "\${NTHREADS} 3 in_15K.fluid out.fluid";
            }
            {
              benchmark = "freqmine"; dir = "apps/freqmine"; lang = "c++";
              sources = [ "fpmax.cpp" "data.cpp" "fp_tree.cpp" "buffer.cpp" "fsout.cpp" "fp_node.cpp" "wtime.cpp" ];
              defines = [ "-Wno-deprecated" ];
              libs = [ "-lm" ];
              args = [ "T10I4D100K_1k.dat" "3" ];
              inputFiles = [ "T10I4D100K_1k.dat" ];
              outputFiles = [ ];
              upstreamRunArgs = "T10I4D100K_1k.dat 3";
              # Upstream opens its input with fopen mode "r+" although it only
              # reads it; the final wall-clock timing line is its only
              # nondeterministic output. The input is opened read-only and the
              # timing line is dropped, so stdout is a function of the input.
              patch = ''
                substituteInPlace data.cpp \
                  --replace-fail 'in = fopen(filename,"r+t");' 'in = fopen(filename,"rt"); /* parsec-flake: read-only */' \
                  --replace-fail 'in = fopen(filename, "r+b");' 'in = fopen(filename, "rb"); /* parsec-flake: read-only */'
                substituteInPlace fpmax.cpp \
                  --replace-fail 'printf ("the data preparation cost %f seconds, the FPgrowth cost %f seconds\n", tdatap - tstart, tend - tdatap);' \
                                 '(void)tstart; (void)tdatap; (void)tend; /* parsec-flake: wall-clock timing line removed */'
              '';
              note = "serial (gcc-serial: no OpenMP); the input is opened read-only (upstream fopen mode r+ needs a writable input); the wall-clock timing printf is removed";
            }
            {
              benchmark = "dedup"; dir = "kernels/dedup"; lang = "c";
              sources = [ "hashtable.c" "util.c" "dedup.c" "rabin.c" "encoder.c" "decoder.c" "mbuffer.c" "sha.c" ];
              # -fcommon: encoder.c/decoder.c/dedup.c share tentative definitions (pre-GCC-10 default).
              defines = [ "-fno-strict-aliasing" "-D_XOPEN_SOURCE=600" "-DENABLE_GZIP_COMPRESSION" "-fcommon" ];
              libs = [ "-lm" "-lz" ];
              # zlib for -DENABLE_GZIP_COMPRESSION; the bundled openssl/sha.h
              # needs OpenSSL's e_os2.h (headers only, nothing is linked).
              needsZlib = true;
              needsOpensslHeaders = true;
              args = [ "-c" "-p" "-v" "-t" "1" "-i" "hamlet.dat" "-o" "output.dat.ddp" ];
              inputFiles = [ "hamlet.dat" ];
              outputFiles = [ "output.dat.ddp" ];
              upstreamRunArgs = "-c -p -v -t \${NTHREADS} -i hamlet.dat -o output.dat.ddp";
            }
          ];
          benchmarkNames = map (b: b.benchmark) benchmarks;
          byName = lib.listToAttrs (map (b: lib.nameValuePair b.benchmark b) benchmarks);

          # Benchmarks not packaged, each with the reason it was not attempted
          # or did not build statically.
          unsupported = {
            x264 = "autotools build with yasm assembly and a video input; not attempted";
            vips = "glib/libxml2 autotools dependency closure; not attempted";
            facesim = "large C++ build with pthread-only task queue (no serial variant); not attempted";
            bodytrack = "C++ autotools build whose serial variant still links the threads library; not attempted";
            raytrace = "MiniView/rtview requires display code unconditionally in its build (X11/OpenGL/GLUT), with no supported headless compile option; not packaged for static musl";
            ferret = "depends on GSL, libjpeg and the LSH toolkit with a pthread pipeline; not attempted";
          };

          # Input data: per benchmark, the extracted test and simdev archives.
          # PARSEC input archives tracked in this repository. Only the test and
          # simdev classes are checked in; simsmall and larger classes live in
          # the separate parsec-3.0-input-sim archive and are not used here.
          # Each archive is pinned by its SHA-256 on top of the source revision.
          inputArchiveSha256 = {
            blackscholes = { test = "92aadef92ac86d234c8fb97e41f20f663efc89b74097a4e4675b382cbbe1e541"; simdev = "d51949f68e87763d9376a30364bf73cabca9c46f06387b9030f155ca8ea556ca"; };
            canneal = { test = "1205d96ba9381135245f455bf7100a2ba99b16903d664681793eb37ea28d66a4"; simdev = "0c8872143c481aa048dccbecf593e0227bd5e1ee5f2ce898e378cededfe10e97"; };
            dedup = { test = "ada9fb08b78e630669e433d975d3fcd9ef88f6e9b31f8969c3a6566e94f72f0a"; simdev = "ee2a1b090f3c1073511e5d17210969c5359ce301874507182b77dcaca243fda3"; };
            fluidanimate = { test = "cb6fb5c56afff6c8c962ec59d0b51e403b3f4ce72f2c963b5c37212492f561e0"; simdev = "bc9e94bb0ea9c21e3759b5cdfac850fbf264b0850b986ab8ae9914331716e85c"; };
            freqmine = { test = "8d776bc3a39264bafd85b3e1021ded3b0e16f7d39f77b534a6c61483090c14e3"; simdev = "3f487f07fd485ccb7a6d118f6f73837cf3f4cd978aee0e2ed15e8d31c160cb9f"; };
          };
          pinnedArchive = b: class:
            let
              path = ./pkgs + "/${b.dir}/inputs/input_${class}.tar";
              expected = inputArchiveSha256.${b.benchmark}.${class};
            in
            if builtins.hashFile "sha256" path == expected then path
            else throw "PARSEC ${b.benchmark} input_${class}.tar differs from its pinned SHA-256";
          hasInputs = b: b.inputFiles != [ ];
          mkInputData = b:
            pkgs.runCommand "parsec-input-data-${b.benchmark}" {
              nativeBuildInputs = [ pkgs.gnutar ];
              passthru.archives = lib.genAttrs [ "test" "simdev" ] (class: {
                path = "pkgs/${b.dir}/inputs/input_${class}.tar";
                sha256 = inputArchiveSha256.${b.benchmark}.${class};
              });
            } ''
              for class in test simdev; do
                mkdir -p "$out/$class"
              done
              tar -xf ${pinnedArchive b "test"} -C "$out/test"
              tar -xf ${pinnedArchive b "simdev"} -C "$out/simdev"
            '';
          inputDataPackages = lib.listToAttrs (map (b: lib.nameValuePair b.benchmark (mkInputData b))
            (lib.filter hasInputs benchmarks));
          additionalInputArchives = {
            raytrace = {
              dir = "apps/raytrace";
              test = "e9a232cea4727315547bb2529bef8c51d89da86b883c88db0863cea25e3b66cc";
              simdev = "c814ad9f4f2742151e8fa4d9b0124eda5c46f7e26fd3e8b32137c26c3675217d";
            };
            x264 = { dir = "apps/x264"; test = "50743ceaa0acba3a096c730f6f4c1321603ee1ef804b5983c975db3ab2c2bc57"; simdev = "cfd4b525bec3f0cd4a4705199bcbe04ae22b7f55dba05b7d8ce88896624d60d0"; };
            bodytrack = { dir = "apps/bodytrack"; test = "45345f312c38d0d263bfbcf8b9b7ebae63bbeef6a3bbfbb044221e0b1e1922ab"; simdev = "45345f312c38d0d263bfbcf8b9b7ebae63bbeef6a3bbfbb044221e0b1e1922ab"; };
            ferret = { dir = "apps/ferret"; test = "197f8146b1abd0eb2165a1c91764780f947a20c536724f384314e2f006af65f4"; simdev = "f821396e6685cf454b8710e10fc4d3f7ddee74dbfa24bb68cf1c4c33c1d17883"; };
            vips = { dir = "apps/vips"; test = "c8c2b41932ac57aa7b13632b2dd0731171479ed52a23855610454a2538fadcc5"; simdev = "c8c2b41932ac57aa7b13632b2dd0731171479ed52a23855610454a2538fadcc5"; };
          };
          mkAdditionalInputData = name: archiveInfo:
            pkgs.runCommand "parsec-input-data-${name}" {
              nativeBuildInputs = [ pkgs.gnutar ];
              passthru.archives = lib.genAttrs [ "test" "simdev" ] (class: {
                path = "pkgs/${archiveInfo.dir}/inputs/input_${class}.tar";
                sha256 = archiveInfo.${class};
              });
            } ''
              mkdir -p "$out/test" "$out/simdev"
              ${lib.concatMapStringsSep "\n" (class:
                let archive = ./pkgs + "/${archiveInfo.dir}/inputs/input_${class}.tar";
                in if builtins.hashFile "sha256" archive != archiveInfo.${class}
                   then throw "PARSEC ${name} input_${class}.tar differs from pinned SHA-256"
                   else ''tar -xf ${archive} -C "$out/${class}"'') [ "test" "simdev" ]}
            '';
          allInputDataPackages = inputDataPackages
            // lib.mapAttrs mkAdditionalInputData additionalInputArchives
            // { facesim = (import ./nix/facesim-inputs.nix { inherit pkgs; }).data; };
          inputData = pkgs.runCommand "parsec-input-data" { } ''
            mkdir -p "$out"
            ${lib.concatMapStringsSep "\n" (name: ''ln -s ${allInputDataPackages.${name}} "$out/${name}"'')
              (lib.attrNames allInputDataPackages)}
          '';

          mkManifest = { entries, targetTriple, libcName, isStatic, nonPie, optimization, cflags, ldflags }:
            pkgs.writeText "manifest.json" (builtins.toJSON {
              schema = 1;
              suite = "parsec";
              implementation = "parsec-3.0";
              package_system = system;
              target_triple = targetTriple;
              optimization = optimization;
              benchmarks = map (b: {
                benchmark = b.benchmark;
                implementation = "parsec-3.0";
                version = "3.0";
                mode = "serial";
                threading = "serial";
                binary = "bin/${b.benchmark}${b.suffix}";
                args = b.args;
                upstream_run_args = b.upstreamRunArgs;
                input_class = if hasInputs b then "simdev" else "simdev (command-line generated input)";
                input_files = b.inputFiles;
                input_data = lib.listToAttrs (map (file: lib.nameValuePair file "${b.benchmark}/simdev/${file}") b.inputFiles);
                input_archive = if hasInputs b then {
                  path = "pkgs/${b.dir}/inputs/input_simdev.tar";
                  sha256 = inputArchiveSha256.${b.benchmark}.simdev;
                } else null;
                output_files = b.outputFiles;
                source_dir = "pkgs/${b.dir}/src";
                sources = b.sources;
                language = b.lang;
                source_patched = (b.patch or "") != "";
                note = b.note or null;
                optimization = optimization;
                cflags = cflags ++ lib.optional (b.lang == "c++") "-std=gnu++98" ++ b.defines;
                ldflags = ldflags;
                libs = b.libs;
                target_triple = targetTriple;
                libc = libcName;
                static = isStatic;
                non_pie = nonPie;
              }) entries;
              unsupported = unsupported;
              input_data_layout = "<benchmark>/<test|simdev>/<file> from pkgs/<dir>/inputs/input_<class>.tar";
            });

          mkParsec =
            { stdenv
            , name
            , entries ? benchmarks
            , staticLink ? false
            , suffix ? ""
            , optimization ? "-O2"
            , archFlags ? [ ]
            , targetTriple ? stdenv.hostPlatform.config
            , libcName ? (if stdenv.hostPlatform.isMusl then "musl" else "glibc")
            , zlib ? null
            , openssl ? null
            }:
            let
              entriesWithSuffix = map (b: b // { inherit suffix; }) entries;
              cflags = [ optimization "-g" ] ++ lib.optionals staticLink [ "-fno-PIE" ] ++ archFlags;
              ldflags = lib.optionals staticLink [ "-static" "-no-pie" ];
              cc = "${stdenv.cc.targetPrefix}gcc";
              cxx = "${stdenv.cc.targetPrefix}g++";
              manifest = mkManifest {
                entries = entriesWithSuffix;
                inherit targetTriple libcName optimization cflags ldflags;
                isStatic = staticLink;
                nonPie = staticLink;
              };
              zlibFlags = b: lib.optionalString (b.needsZlib or false)
                "-I${lib.getDev zlib}/include -L${if staticLink then zlib.static else zlib}/lib"
                # The bundled openssl/ headers come first (-I.); only headers the
                # bundle lacks (e_os2.h and its includes) fall through to OpenSSL.
                + lib.optionalString (b.needsOpensslHeaders or false) " -I. -idirafter ${lib.getDev openssl}/include";
              buildOne = b:
                let
                  compiler = if b.lang == "c" then cc else cxx;
                  # nr_routines.c is C code compiled as C++ by the upstream Makefile.
                  langFlag = src: lib.optionalString (b.lang == "c++" && lib.hasSuffix ".c" src) "-x c++";
                  # PARSEC 3.0's C++ is C++98 (musl defines NULL as nullptr from C++11 on).
                  flags = lib.concatStringsSep " " (cflags ++ lib.optional (b.lang == "c++") "-std=gnu++98" ++ b.defines);
                in ''
                  echo "== ${b.benchmark}"
                  rm -rf "build/${b.benchmark}"
                  mkdir -p "build/${b.benchmark}"
                  cp -r pkgs/${b.dir}/src/. "build/${b.benchmark}/"
                  chmod -R u+w "build/${b.benchmark}"
                  (
                    cd "build/${b.benchmark}"
                    ${b.patch or ""}
                    ${lib.concatMapStringsSep "\n" (src: ''
                      ${compiler} ${flags} ${zlibFlags b} ${langFlag src} -c ${src} -o ${src}.o
                    '') b.sources}
                    ${compiler} ${flags} ${lib.concatStringsSep " " ldflags} ${zlibFlags b} \
                      ${lib.concatMapStringsSep " " (src: "${src}.o") b.sources} \
                      ${lib.concatStringsSep " " b.libs} -o ${b.benchmark}${suffix}
                  )
                '';
            in
            stdenv.mkDerivation {
              pname = name;
              version = "3.0";
              # Only the selected benchmarks' source directories.
              src = lib.fileset.toSource {
                root = ./.;
                fileset = lib.fileset.unions (map (b: ./pkgs + "/${b.dir}/src") entries);
              };

              nativeBuildInputs = with pkgs; [ coreutils gnused ];
              buildInputs = lib.optional (zlib != null) zlib;
              dontConfigure = true;
              dontStrip = true;
              dontPatchELF = staticLink;
              dontFixup = staticLink;

              buildPhase = ''
                runHook preBuild
                ${lib.concatMapStringsSep "\n" buildOne entriesWithSuffix}
                runHook postBuild
              '';

              installPhase = ''
                runHook preInstall
                mkdir -p "$out/bin"
                ${lib.concatMapStringsSep "\n" (b: ''
                  install -m755 "build/${b.benchmark}/${b.benchmark}${suffix}" "$out/bin/${b.benchmark}${suffix}"
                '') entriesWithSuffix}
                cp ${manifest} "$out/manifest.json"
                runHook postInstall
              '';

              meta = {
                description = "PARSEC 3.0 serial benchmark binaries (${targetTriple})";
                platforms = lib.platforms.linux;
              };
            };

          x86MuslPkgs = pkgs.pkgsCross.musl64;
          aarch64MuslPkgs = pkgs.pkgsCross.aarch64-multiplatform-musl;
          # Static guest policy (as Phoenix's static guests): non-PIE, -O2 -g,
          # no AVX and no auto-vectorization for x86-64. FP contraction is off
          # on both guests so the same source computes the same IEEE results
          # on x86-64 (no FMA in the baseline ISA) and on AArch64 (where GCC
          # would otherwise fuse multiply-adds).
          x86GuestFlags = [ "-mno-avx" "-mno-avx2" "-fno-tree-vectorize" "-ffp-contract=off" ];
          aarch64GuestFlags = [ "-fno-tree-vectorize" "-ffp-contract=off" ];
          mkStatic = { muslPkgs, arch, flags, only ? null }:
            let entries = if only == null then benchmarks else [ byName.${only} ];
            in mkParsec {
              stdenv = muslPkgs.stdenv;
              name = "parsec-${arch}-musl-static-serial${lib.optionalString (only != null) "-${only}"}";
              inherit entries;
              staticLink = true;
              suffix = "-serial-static-musl";
              archFlags = flags;
              targetTriple = "${arch}-linux-musl";
              libcName = "musl";
              zlib = if lib.any (b: b.needsZlib or false) entries then muslPkgs.zlib else null;
              openssl = if lib.any (b: b.needsOpensslHeaders or false) entries then muslPkgs.openssl else null;
            };
          guestFamilies = {
            x86_64 = { muslPkgs = x86MuslPkgs; arch = "x86_64"; flags = x86GuestFlags; };
            aarch64 = { muslPkgs = aarch64MuslPkgs; arch = "aarch64"; flags = aarch64GuestFlags; };
          };
          extraPackages = family:
            let
              targetTriple = "${family.arch}-linux-musl";
              common = { inherit pkgs targetTriple; muslPkgs = family.muslPkgs; arch = family.arch; flags = family.flags; };
            in {
              x264 = import ./nix/x264.nix common;
              bodytrack = import ./nix/bodytrack.nix common;
              facesim = import ./nix/facesim.nix common;
              raytrace = import ./nix/raytrace.nix common;
              ferret = import ./nix/ferret.nix common;
              vips = import ./nix/vips.nix common;
            };
          mergeStatic = family: base: extras:
            pkgs.runCommand "parsec-${family.arch}-musl-static-serial" {
              nativeBuildInputs = [ pkgs.python3 pkgs.coreutils ];
            } ''
              mkdir -p "$out/bin"
              cp -a ${base}/bin/. "$out/bin/"
              chmod -R u+w "$out/bin"
              ${lib.concatMapStringsSep "\n" (drv: ''cp -a ${drv}/bin/${drv.passthru.benchmark}-serial-static-musl "$out/bin/"; chmod -R u+w "$out/bin"'') extras}
              python - "$out" ${base}/manifest.json ${lib.concatMapStringsSep " " (drv: "${drv}/manifest.json") extras} <<'PY'
              import json, pathlib, sys
              out = pathlib.Path(sys.argv[1])
              base = json.loads(pathlib.Path(sys.argv[2]).read_text())
              additions = [json.loads(pathlib.Path(p).read_text()) for p in sys.argv[3:]]
              base["benchmarks"].extend(additions)
              included = {item["benchmark"] for item in additions}
              base["unsupported"] = {name: reason for name, reason in base["unsupported"].items() if name not in included}
              (out / "manifest.json").write_text(json.dumps(base, indent=2, sort_keys=True) + "\n")
              PY
            '';
          guestPackages = lib.concatMapAttrs (arch: family:
            let
              extras = extraPackages family;
              standalone = lib.mapAttrs' (name: drv: lib.nameValuePair
                "parsec-${arch}-musl-static-serial-${name}" drv) extras;
            in {
              "parsec-${arch}-musl-static-serial" = mergeStatic family (mkStatic family) (lib.attrValues extras);
            }
            // lib.listToAttrs (map (name: lib.nameValuePair "parsec-${arch}-musl-static-serial-${name}"
                 (mkStatic (family // { only = name; }))) benchmarkNames)
            // standalone
          ) guestFamilies;
          nativePackages = lib.optionalAttrs (pkgs.stdenv.hostPlatform.isx86_64 || pkgs.stdenv.hostPlatform.isAarch64) {
            parsec-serial = mkParsec {
              stdenv = pkgs.stdenv;
              name = "parsec-serial";
              suffix = "-serial";
              zlib = pkgs.zlib;
              openssl = pkgs.openssl;
            };
          };
        in
        guestPackages // nativePackages // {
          parsec-input-data = inputData;
        } // lib.mapAttrs' (name: drv: lib.nameValuePair "parsec-input-data-${name}" drv) allInputDataPackages // {
          default = nativePackages.parsec-serial or guestPackages.parsec-x86_64-musl-static-serial;
        });

      checks = forAllSystems (pkgs: system:
        let
          lib = pkgs.lib;
          check = arch: elfMachine:
            let pkg = self.packages.${system}."parsec-${arch}-musl-static-serial";
            in pkgs.runCommand "check-parsec-${arch}-musl-static-serial" {
              nativeBuildInputs = with pkgs; [ file binutils gnugrep jq ];
            } ''
              set -eu
              for binary in ${pkg}/bin/*; do
                file "$binary" | tee file.out
                grep -q 'ELF 64-bit LSB executable, ${elfMachine}' file.out
                grep -q 'statically linked' file.out
                readelf -h "$binary" | grep -q 'Type:.*EXEC'
                if readelf -l "$binary" | grep -q INTERP; then
                  echo "unexpected INTERP program header: $binary" >&2
                  exit 1
                fi
              done
              test "$(jq '.benchmarks | length' ${pkg}/manifest.json)" -ge 4
              jq -e '.benchmarks | all(.static and .non_pie and .threading == "serial")' ${pkg}/manifest.json
              test -e ${self.packages.${system}.parsec-input-data}/canneal/simdev/100.nets
              touch $out
            '';
        in
        {
          parsec-x86_64-musl-static-serial = check "x86_64" "x86-64";
          parsec-aarch64-musl-static-serial = check "aarch64" "ARM aarch64";
        } // lib.optionalAttrs (builtins.elem system [ "aarch64-linux" "x86_64-linux" ]) {
          deterministic-serial-guests =
            let
              arch = if system == "aarch64-linux" then "aarch64" else "x86_64";
              packages = map (name:
                self.packages.${system}."parsec-${arch}-musl-static-serial-${name}")
                [ "facesim" "raytrace" "vips" "ferret" "x264" "swaptions" ];
            in pkgs.runCommand "check-parsec-deterministic-serial-guests" {
              nativeBuildInputs = [ pkgs.python3 ];
            } ''
              python ${./nix/check-serial-guests.py} \
                ${self.packages.${system}.parsec-input-data} \
                ${lib.escapeShellArgs (map toString packages)} > "$out"
            '';
        });
    };
}
