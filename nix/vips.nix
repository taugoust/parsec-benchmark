{ pkgs, muslPkgs, arch, flags, targetTriple, suffix ? "-serial-static-musl" }:
let
  lib = pkgs.lib;
  stdenv = muslPkgs.stdenv;
  staticPkgs = muslPkgs.pkgsStatic;
  args = [ "im_benchmark" "barbados_256x288.v" "output.v" ];
  configureFlags = [
    "--disable-shared"
    "--disable-cxx"
    "--disable-threads"
    "--without-fftw3"
    "--without-magick"
    "--without-liboil"
    "--without-lcms"
    "--without-OpenEXR"
    "--without-matio"
    "--without-pangoft2"
    "--without-tiff"
    "--without-jpeg"
    "--without-zip"
    "--without-png"
    "--without-libexif"
    "--without-python"
    "--without-x"
    "--without-v4l"
  ];
in
stdenv.mkDerivation {
  pname = "parsec-vips-${arch}-musl-static-serial";
  version = "7.22.1";
  src = ../pkgs/apps/vips/src;

  nativeBuildInputs = [ pkgs.pkg-config pkgs.gettext pkgs.gnumake pkgs.binutils ];
  buildInputs = with staticPkgs; [ glib libxml2 zlib ];
  inherit configureFlags;
  configurePlatforms = [ "build" "host" ];
  postPatch = ''
    # The bundle calls every guest program.elf. Preserve VIPS multicall
    # dispatch as its upstream name instead of selecting a program.elf op.
    substituteInPlace tools/iofuncs/vips.c --replace-fail 'im_init_world( argv[0] )' 'im_init_world( "vips" )'
  '';
  preConfigure = "chmod +x configure";
  preInstall = "chmod +x mkinstalldirs";
  doCheck = false;
  dontStrip = true;
  dontPatchELF = true;
  dontFixup = true;
  dontDisableStatic = true;
  enableParallelBuilding = true;

  CFLAGS = lib.concatStringsSep " " (flags ++ [ "-O2" "-g" "-fno-PIE" "-std=gnu89" ]);
  LDFLAGS = "-Wl,-static -static-libgcc -no-pie";
  PKG_CONFIG = "${pkgs.pkg-config}/bin/pkg-config --static";
  PKG_CONFIG_PATH = lib.makeSearchPath "lib/pkgconfig" (map lib.getDev (with staticPkgs; [ glib libxml2 zlib ]));

  postInstall = ''
    test -x "$out/bin/vips"
    if readelf -l "$out/bin/vips" | grep -q INTERP; then
      echo "vips unexpectedly has a dynamic interpreter" >&2
      exit 1
    fi
    mv "$out/bin/vips" "$out/bin/vips${suffix}"
    cat > "$out/manifest.json" <<'JSON'
    ${builtins.toJSON {
      schema = 1;
      suite = "parsec";
      implementation = "parsec-3.0";
      benchmark = "vips";
      version = "7.22.1";
      mode = "serial";
      threading = "serial";
      binary = "bin/vips${suffix}";
      inherit args;
      input_class = "simdev";
      input_files = [ "barbados_256x288.v" ];
      input_data = { "barbados_256x288.v" = "vips/simdev/barbados_256x288.v"; };
      output_files = [ "output.v" ];
      source_dir = "pkgs/apps/vips/src";
      sources = [ "libvips/other/im_benchmark.c" ];
      language = "c";
      source_patched = true;
      optimization = "-O2";
      cflags = flags ++ [ "-O2" "-g" "-fno-PIE" "-std=gnu89" ];
      ldflags = [ "-static" "-no-pie" ];
      libs = [ "glib" "libxml2" "zlib" ];
      target_triple = targetTriple;
      libc = "musl";
      static = true;
      non_pie = true;
      note = "VIPS 7.22.1 serial build with optional image formats disabled. "
        + "Dispatcher initialization preserves multicall behavior after relocation to program.elf. "
        + "History timestamps use Unix epoch with TZ=UTC, without changing image computation.";
    }}
    JSON
  '';

  passthru = {
    benchmark = "vips";
    inherit args;
    inputArchive = "pkgs/apps/vips/inputs/input_simdev.tar";
    inputArchiveSha256 = builtins.hashFile "sha256" ../pkgs/apps/vips/inputs/input_simdev.tar;
  };

  meta = {
    description = "PARSEC 3.0 serial vips benchmark (${targetTriple})";
    platforms = lib.platforms.linux;
  };
}
